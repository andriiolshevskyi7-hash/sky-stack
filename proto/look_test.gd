extends Node
## PROTOTYPE look test (not part of the game): a mountain valley with a
## river, the physical sky and volumetric clouds, WWII-style propeller
## fighters as lit voxel models, smoke and contrails, a simple text HUD -
## rendered small and shown as crisp pixel art with an ordered-dither
## palette pass. Two set-ups after the reference images:
##   --scene=1  day over snowy mountains, banking behind a smoking enemy
##   --scene=2  sunset towards the sun over a river valley
## Run: godot res://proto/look_test.tscn -- --scene=1 [--shot=out.png --frames=N]

const SIZE := 24000.0
const HN := 512
const AX := Vector2(-0.5667, -0.8239) # river axis = the sun's azimuth

var scene := 1
var view_yaw := 1.0
var low := Vector2i(480, 270)
var shot := ""
var frames := 90
var _frame := 0

var sv: SubViewport
var cam: Camera3D
var daynight: DayNight
var clouds: Clouds
var hud: Control
var player: Node3D
var enemies: Array[Node3D] = []
var target: Node3D
var plane_mesh: ArrayMesh
var hmap: Image
var _ribbons: Array = [] # [points, width, alpha]
var _ribbon_im := ImmediateMesh.new()


func _ready() -> void:
	process_priority = 100
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--scene="):
			scene = int(a.substr(8))
		elif a.begins_with("--shot="):
			shot = a.substr(7)
		elif a.begins_with("--frames="):
			frames = int(a.substr(9))
		elif a.begins_with("--yaw="):
			view_yaw = float(a.substr(6))
		elif a.begins_with("--lowh="):
			var h := int(a.substr(7))
			low = Vector2i(int(round(h * 16.0 / 9.0)), h)
	var t0 := Time.get_ticks_msec()
	_build_view()
	_build_world()
	_build_planes()
	_setup_scene()
	_build_hud()
	print("look test built in %d ms" % (Time.get_ticks_msec() - t0))


# ---------------------------------------------------------------- view

func _build_view() -> void:
	sv = SubViewport.new()
	sv.size = low
	sv.own_world_3d = true
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(sv)
	var tr := TextureRect.new()
	tr.texture = sv.get_texture()
	tr.set_anchors_preset(Control.PRESET_FULL_RECT)
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var m := ShaderMaterial.new()
	m.shader = preload("res://proto/pixel_post.gdshader")
	m.set_shader_parameter("src", sv.get_texture())
	m.set_shader_parameter("low", Vector2(low))
	tr.material = m
	var cl := CanvasLayer.new()
	cl.layer = -1
	add_child(cl)
	cl.add_child(tr)


# ---------------------------------------------------------------- world

func _build_world() -> void:
	cam = Camera3D.new()
	cam.fov = 52.0
	cam.near = 0.5
	cam.far = 40000.0
	sv.add_child(cam)
	var env := Environment.new()
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = preload("res://shaders/sky.gdshader")
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	cam.environment = env
	daynight = DayNight.new()
	daynight.env = env
	daynight.sky_mat = sky_mat
	daynight.t = 0.36 if scene == 1 else 0.7445
	daynight.ground_albedo = Vector3(0.22, 0.2, 0.17)
	sv.add_child(daynight)
	clouds = Clouds.new()
	clouds.daynight = daynight
	sv.add_child(clouds)
	clouds.set_quality(2)
	clouds.vol.visible = false # painted puff clouds instead (below)
	if scene == 1:
		clouds.set_layer(1900.0, 650.0)
		clouds.cover = 0.74
	else:
		clouds.set_layer(3500.0, 700.0)
		clouds.cover = 0.7
	RenderingServer.global_shader_parameter_set("cloud_cover", clouds.cover - Clouds.VOL_OFFSET)
	RenderingServer.global_shader_parameter_set("gfx_quality", 2.0)
	RenderingServer.global_shader_parameter_set("jet_pos", Vector3(0, -99999, 0))
	RenderingServer.global_shader_parameter_set("jet_shadow_size", 0.0001)
	RenderingServer.global_shader_parameter_set("fade_radius", 0.0)
	RenderingServer.global_shader_parameter_set("fog_far", 30000.0)
	# terrain
	hmap = _make_heightmap()
	var ht := ImageTexture.create_from_image(hmap)
	var terrain := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(SIZE, SIZE)
	pm.subdivide_width = 383
	pm.subdivide_depth = 383
	terrain.mesh = pm
	var tm := ShaderMaterial.new()
	tm.shader = preload("res://proto/terrain.gdshader")
	tm.set_shader_parameter("hmap", ht)
	tm.set_shader_parameter("detail", Stacks.water_nrm_tex)
	tm.set_shader_parameter("size", SIZE)
	tm.set_shader_parameter("snowline", 950.0 if scene == 1 else 1700.0)
	terrain.material_override = tm
	terrain.custom_aabb = AABB(Vector3(-SIZE, -200, -SIZE), Vector3(SIZE * 2, 5000, SIZE * 2))
	sv.add_child(terrain)
	# the river (a water plane the land rises out of)
	var water := MeshInstance3D.new()
	var wm := PlaneMesh.new()
	wm.size = Vector2(SIZE, SIZE)
	water.mesh = wm
	water.position.y = 95.0
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded;
#include "res://shaders/common.gdshaderinc"
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 body = vec3(0.03, 0.08, 0.1) * (ambient * 0.8 + 0.2);
	vec3 c = water_shade(body, wpos, 0.8);
	// a broad glittering path towards a low sun
	vec3 v = normalize(cam_pos - wpos);
	vec3 r = reflect(-v, vec3(0.0, 1.0, 0.0));
	float rs = max(dot(r, normalize(sun_dir)), 0.0);
	float glit = step(0.55, texture(water_nrm, wpos.xz / 9.0 + TIME * 0.02).b);
	c += sun_col * (pow(rs, 40.0) * (1.0 + 3.0 * glit) + pow(rs, 6.0) * 0.15) * (1.0 - night);
	ALBEDO = fogged(c, wpos);
}
"""
	var wmat := ShaderMaterial.new()
	wmat.shader = sh
	water.material_override = wmat
	sv.add_child(water)
	_build_puff_clouds()
	# contrail ribbons
	var rib := MeshInstance3D.new()
	rib.mesh = _ribbon_im
	var rm := ShaderMaterial.new()
	rm.shader = preload("res://shaders/ribbon.gdshader")
	rm.set_shader_parameter("brightness", 1.1)
	rib.material_override = rm
	rib.custom_aabb = AABB(Vector3(-1e6, -1e5, -1e6), Vector3(2e6, 2e5, 2e6))
	sv.add_child(rib)


## Painted cumulus: clusters of lit sphere puffs (proto/cloud_puff.gdshader).
func _build_puff_clouds() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11 if scene == 1 else 23
	var centre := _ac_to_world(1800.0, _river_c(1800.0) + 900.0) if scene == 1 else _ac_to_world(-2600.0, _river_c(-2600.0))
	var specs: Array = [] # [pos, radius, base, height, seed]
	var count := 70 if scene == 1 else 55
	for c in count:
		var a := rng.randf() * TAU
		var dist := rng.randf_range(250.0, 9000.0)
		var cx := centre.x + cos(a) * dist
		var cz := centre.y + sin(a) * dist
		var base := rng.randf_range(1700.0, 3500.0) if scene == 1 else rng.randf_range(3000.0, 4300.0)
		var w := rng.randf_range(160.0, 420.0)
		var hgt := w * rng.randf_range(0.45, 0.8)
		var n := int(w / 9.0)
		for i in n:
			# dome: bigger puffs low and in the middle, flat base
			var u := Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1))
			if u.length() > 1.0:
				u = u.normalized() * rng.randf()
			var top := hgt * sqrt(maxf(1.0 - u.length_squared(), 0.0))
			var y := base + rng.randf() * top * 0.85
			var r := lerpf(w * 0.32, w * 0.12, u.length()) * rng.randf_range(0.7, 1.15)
			specs.append([Vector3(cx + u.x * w, y + r * 0.35, cz + u.y * w * 0.7), r, base, hgt, rng.randf()])
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = QuadMesh.new()
	mm.instance_count = specs.size()
	for i in specs.size():
		var sp: Array = specs[i]
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, sp[0]))
		mm.set_instance_custom_data(i, Color(sp[1], sp[2], sp[4], sp[3]))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	var m := ShaderMaterial.new()
	m.shader = preload("res://proto/cloud_puff.gdshader")
	mi.material_override = m
	mi.custom_aabb = AABB(Vector3(-1e6, -1e5, -1e6), Vector3(2e6, 2e5, 2e6))
	sv.add_child(mi)


func _river_c(a: float) -> float:
	return 1100.0 * sin(a / 2600.0) + 450.0 * sin(a / 870.0 + 1.0)


func _ac_to_world(a: float, c: float) -> Vector2:
	return AX * a + Vector2(-AX.y, AX.x) * c


func _make_heightmap() -> Image:
	var rn := FastNoiseLite.new()
	rn.seed = 3
	rn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	rn.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	rn.fractal_octaves = 6
	rn.frequency = 1.0 / 95.0
	var ri := rn.get_image(HN, HN)
	var mn := FastNoiseLite.new()
	mn.seed = 8
	mn.frequency = 1.0 / 230.0
	mn.fractal_octaves = 2
	var mi := mn.get_image(HN, HN)
	var img := Image.create(HN, HN, false, Image.FORMAT_RF)
	for y in HN:
		for x in HN:
			var wx := (x + 0.5) / HN * SIZE - SIZE * 0.5
			var wz := (y + 0.5) / HN * SIZE - SIZE * 0.5
			var r := ri.get_pixel(x, y).r
			var m := mi.get_pixel(x, y).r
			# broad massifs (m) carved by sharp ridges (r)
			var h := 2900.0 * (0.2 + 0.8 * m * m) * pow(r, 1.25)
			var a := wx * AX.x + wz * AX.y
			var c := -wx * AX.y + wz * AX.x
			var d := absf(c - _river_c(a))
			var valley := smoothstep(150.0, 2900.0, d)
			h = lerpf(150.0 + 70.0 * m, h, valley * valley)
			var rw := 110.0 + 60.0 * sin(a / 1300.0)
			if d < rw:
				h = lerpf(60.0, h, smoothstep(rw * 0.6, rw, d))
			img.set_pixel(x, y, Color(h, 0, 0))
	return img


func _height(wx: float, wz: float) -> float:
	var x := clampi(int((wx + SIZE * 0.5) / SIZE * HN), 0, HN - 1)
	var y := clampi(int((wz + SIZE * 0.5) / SIZE * HN), 0, HN - 1)
	return hmap.get_pixel(x, y).r


# ---------------------------------------------------------------- planes

const PAL_PLAYER := [Color(0.36, 0.42, 0.3), Color(0.24, 0.3, 0.22), Color(0.62, 0.7, 0.78), Color(0.85, 0.7, 0.18),
	Color(0.1, 0.15, 0.17), Color(0.12, 0.14, 0.12), Color(0.25, 0.2, 0.18), Color(0.15, 0.17, 0.14),
	Color(0.92, 0.92, 0.9), Color(0.12, 0.22, 0.55), Color(0.92, 0.92, 0.9), Color(0.08, 0.08, 0.08)]
const PAL_ENEMY := [Color(0.42, 0.36, 0.26), Color(0.27, 0.3, 0.22), Color(0.62, 0.62, 0.6), Color(0.7, 0.18, 0.14),
	Color(0.1, 0.15, 0.17), Color(0.15, 0.15, 0.14), Color(0.25, 0.2, 0.18), Color(0.6, 0.15, 0.12),
	Color(0.92, 0.92, 0.9), Color(0.7, 0.12, 0.1), Color(0.92, 0.92, 0.9), Color(0.08, 0.08, 0.08)]


func _build_planes() -> void:
	var t0 := Time.get_ticks_msec()
	plane_mesh = ProtoVoxelPlane.new().build()
	print("voxel plane: %d triangles in %d ms" % [plane_mesh.surface_get_array_len(0) / 3, Time.get_ticks_msec() - t0])


func _plane(pal: Array) -> Node3D:
	var root := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = plane_mesh
	var m := ShaderMaterial.new()
	m.shader = preload("res://proto/plane_lit.gdshader")
	var pv := PackedVector3Array()
	for c: Color in pal:
		pv.append(Vector3(c.r, c.g, c.b))
	m.set_shader_parameter("pal", pv)
	mi.material_override = m
	root.add_child(mi)
	var ol := MeshInstance3D.new()
	ol.mesh = plane_mesh
	var om := ShaderMaterial.new()
	om.shader = preload("res://proto/outline.gdshader")
	ol.material_override = om
	root.add_child(ol)
	var prop := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(3.3, 3.3)
	prop.mesh = q
	var pm := ShaderMaterial.new()
	pm.shader = preload("res://proto/prop.gdshader")
	pm.render_priority = 1
	prop.material_override = pm
	prop.position = Vector3(0, 0.07, -4.3)
	root.add_child(prop)
	sv.add_child(root)
	return root


func _orient(n: Node3D, pos: Vector3, yaw: float, pitch: float, roll: float) -> void:
	n.global_transform = Transform3D(Basis.from_euler(Vector3(pitch, yaw, roll)), pos)


# ---------------------------------------------------------------- set-ups

func _setup_scene() -> void:
	var sun_yaw := atan2(-AX.x, -AX.y)
	if scene == 1:
		var g := _ac_to_world(1800.0, _river_c(1800.0) + 900.0)
		var p := Vector3(g.x, 3290.0, g.y)
		var yaw := sun_yaw + view_yaw
		var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
		var right := Vector3(cos(yaw), 0.0, -sin(yaw))
		player = _plane(PAL_PLAYER)
		_orient(player, p, yaw, 0.1, -0.85)
		var b := player.global_basis
		cam.global_position = p + b * Vector3(-1.5, 7.2, 15.5)
		cam.look_at(p + b * Vector3(0.5, 0.5, -45.0), b.y.lerp(Vector3.UP, 0.65).normalized())
		var e := _plane(PAL_ENEMY)
		var ep := p + fwd * 330.0 + Vector3.UP * 70.0 + right * 45.0
		_orient(e, ep, yaw - 0.55, 0.2, 0.5)
		enemies.append(e)
		target = e
		# long smoke trail from the hit enemy, sagging and widening
		var fe := -e.global_basis.z
		var pts: Array = []
		for i in 110:
			var s := i * 6.0
			pts.append(ep - fe * (s + 6.0) + Vector3(0, -s * s * 0.0004, 0) + b.x * sin(s * 0.01) * 12.0)
		_smoke(pts, 2.2, 26.0, true)
		# our spiral wingtip trail and the enemy's earlier loop

	else:
		var a0 := -2600.0
		var g := _ac_to_world(a0, _river_c(a0))
		var p := Vector3(g.x, 3250.0, g.y)
		player = _plane(PAL_PLAYER)
		_orient(player, p, sun_yaw, -0.05, 0.03)
		var b := player.global_basis
		cam.global_position = p + b * Vector3(0.0, 3.9, 12.5)
		cam.look_at(p + b * Vector3(0.0, 0.6, -40.0), Vector3.UP)
		var e1 := _plane(PAL_ENEMY)
		_orient(e1, p + b * Vector3(-75.0, 52.0, -270.0), sun_yaw + 1.3, 0.05, 0.25)
		var e2 := _plane(PAL_ENEMY)
		var e2p := p + b * Vector3(150.0, 30.0, -330.0)
		_orient(e2, e2p, sun_yaw - 2.2, -0.25, -0.7)
		var e3 := _plane(PAL_PLAYER)
		_orient(e3, p + b * Vector3(-150.0, 30.0, -520.0), sun_yaw + 0.4, 0.0, 0.2)
		var e4 := _plane(PAL_ENEMY)
		_orient(e4, p + b * Vector3(230.0, 65.0, -560.0), sun_yaw - 1.0, 0.1, -0.3)
		enemies.append_array([e1, e2, e3, e4])
		target = e1
		# the burning enemy: fire at the engine, a black trail behind
		var fe := -e2.global_basis.z
		var pts: Array = []
		for i in 90:
			var s := i * 5.0
			pts.append(e2p - fe * (s + 4.0) + Vector3(0, s * 0.18 - s * s * 0.0002, 0))
		_smoke(pts, 2.0, 18.0, true)
		# thin contrails
		var l1: Array[Vector3] = []
		for i in 30:
			l1.append(e1.global_position - (-e1.global_basis.z) * (i * 6.0 + 6.0))
		_ribbons.append([l1, 0.9, 0.7])
		var l2: Array[Vector3] = []
		for i in 40:
			l2.append(e4.global_position - (-e4.global_basis.z) * (i * 6.0 + 6.0) + Vector3(0, -i * i * 0.03, 0))
		_ribbons.append([l2, 1.1, 0.6])
	daynight.cam_alt = cam.global_position.y


func _spiral_trail(p: Vector3, b: Basis) -> void:
	# the player's past path: a descending turn, both wingtips leave vortices
	var right := Vector3(b.x.x, 0, b.x.z).normalized()
	var fwd := Vector3(-b.z.x, 0, -b.z.z).normalized()
	var r := 160.0
	var c := p - right * r
	for side in [-1.0, 1.0]:
		var pts: Array[Vector3] = []
		for i in 120:
			var a := -i / 119.0 * PI * 1.55
			var dir := right * cos(a) + fwd * sin(a)
			var tan := (-right * sin(a) + fwd * cos(a))
			var q := c + dir * r + Vector3(0, -a * 42.0, 0)
			var sd: float = side
			var lat := dir * (5.0 * sd) + Vector3(0, 1.5 * sd, 0)
			pts.append(q + lat - tan * 6.0)
		_ribbons.append([pts, 4.0, 0.95])


func _smoke(pts: Array, s0: float, s1: float, fire: bool) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	var q := QuadMesh.new()
	mm.mesh = q
	var n := pts.size()
	var extra := 8 if fire else 0
	mm.instance_count = n * 4 + extra
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var k := 0
	for i in n:
		var t := float(i) / n
		for j in 4:
			var sz := (s0 + t * s1) * rng.randf_range(0.5, 1.3)
			var pp: Vector3 = pts[i] + Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * (s0 + t * s1) * 0.6
			mm.set_instance_transform(k, Transform3D(Basis.IDENTITY, pp))
			var g := lerpf(0.07, 0.36, pow(t, 0.7)) + rng.randf() * 0.06
			mm.set_instance_color(k, Color(g, g, g * 1.05, lerpf(0.75, 0.0, pow(t, 0.8)) * rng.randf_range(0.5, 1.0)))
			mm.set_instance_custom_data(k, Color(sz, 0.0, rng.randf(), 0))
			k += 1
	for i in extra:
		var pp: Vector3 = pts[0] + Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * 1.5 + (pts[1] - pts[0]) * (i / 4.0)
		mm.set_instance_transform(k, Transform3D(Basis.IDENTITY, pp))
		mm.set_instance_color(k, Color(1.0, 0.45 + rng.randf() * 0.2, 0.1, 0.95))
		mm.set_instance_custom_data(k, Color(rng.randf_range(2.0, 4.0), 1.0, rng.randf(), 0))
		k += 1
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	var m := ShaderMaterial.new()
	m.shader = preload("res://proto/smoke.gdshader")
	mi.material_override = m
	mi.custom_aabb = AABB(Vector3(-1e6, -1e5, -1e6), Vector3(2e6, 2e5, 2e6))
	sv.add_child(mi)


func _draw_ribbons() -> void:
	_ribbon_im.clear_surfaces()
	var cp := cam.global_position
	_ribbon_im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for r: Array in _ribbons:
		var pts: Array = r[0]
		var w: float = r[1]
		var al: float = r[2]
		for i in pts.size() - 1:
			var a: Vector3 = pts[i]
			var c: Vector3 = pts[i + 1]
			var t0 := float(i) / pts.size()
			var t1 := float(i + 1) / pts.size()
			var wa := w * (1.0 + t0 * 1.5)
			var wc := w * (1.0 + t1 * 1.5)
			var sa := (c - a).cross(cp - a).normalized() * wa * 0.5
			var sc := (c - a).cross(cp - c).normalized() * wc * 0.5
			var ca := Color(1, 1, 1, al * (1.0 - t0 * 0.7) * clampf(t0 * 12.0, 0.0, 1.0))
			var cc := Color(1, 1, 1, al * (1.0 - t1 * 0.7) * clampf(t1 * 12.0, 0.0, 1.0))
			_rv(ca, Vector2(0, t0), a - sa)
			_rv(ca, Vector2(1, t0), a + sa)
			_rv(cc, Vector2(1, t1), c + sc)
			_rv(ca, Vector2(0, t0), a - sa)
			_rv(cc, Vector2(1, t1), c + sc)
			_rv(cc, Vector2(0, t1), c - sc)
	_ribbon_im.surface_end()


func _rv(c: Color, uv: Vector2, p: Vector3) -> void:
	_ribbon_im.surface_set_color(c)
	_ribbon_im.surface_set_uv(uv)
	_ribbon_im.surface_add_vertex(p)


# ---------------------------------------------------------------- HUD

func _build_hud() -> void:
	var cl := CanvasLayer.new()
	add_child(cl)
	hud = Control.new()
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.draw.connect(_draw_hud)
	cl.add_child(hud)


func _draw_hud() -> void:
	var vs := hud.get_viewport_rect().size
	var f := UI.base_font()
	var fs := 16 if vs.y < 900 else 24
	var k := vs.y / 810.0
	var lines := [["THR", "100 %"], ["SPD", "421 km/h" if scene == 1 else "448 km/h"], ["ALT", "%d m" % int(player.global_position.y)], [], ["MG", "744"], ["CNN", "120"], ["FUEL", "15:42"], [], ["OIL", "97 C"], ["WATER", "108 C"]]
	var y := 34.0 * k
	for l: Array in lines:
		if l.is_empty():
			y += 10.0 * k
			continue
		var c := Color(1, 0.25, 0.2) if l[0] == "OIL" or l[0] == "WATER" else Color(0.95, 0.95, 0.92)
		_txt(f, Vector2(30 * k, y), l[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, c)
		_txt(f, Vector2(130 * k, y), l[1], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, c)
		y += 22.0 * k
	_txt(f, Vector2(30 * k, y + 6 * k), "INSTRUCTOR", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.85, 0.85, 0.85))
	# team score bar
	var bw := 440.0 * k
	var bx := vs.x * 0.5 - bw * 0.5
	hud.draw_rect(Rect2(bx - 4 * k, 14 * k, bw + 8 * k, 14 * k), Color(0.05, 0.05, 0.06))
	hud.draw_rect(Rect2(bx, 17 * k, bw * 0.47, 8 * k), Color(0.15, 0.35, 0.95))
	hud.draw_rect(Rect2(bx + bw * 0.47, 17 * k, bw * 0.53, 8 * k), Color(0.92, 0.15, 0.12))
	for i in 3:
		var dc := Color(0.2, 0.45, 1.0) if i < 2 else Color(1.0, 0.2, 0.15)
		var cx := vs.x * 0.5 + (i - 1) * 24.0 * k
		var pts := PackedVector2Array([Vector2(cx, 34 * k), Vector2(cx + 7 * k, 41 * k), Vector2(cx, 48 * k), Vector2(cx - 7 * k, 41 * k)])
		hud.draw_colored_polygon(pts, dc)
	# compass / radar
	var cc := Vector2(vs.x - 110 * k, 110 * k)
	var rr := 84.0 * k
	hud.draw_circle(cc, rr, Color(0.1, 0.12, 0.18, 0.55))
	hud.draw_arc(cc, rr, 0, TAU, 64, Color(0.75, 0.78, 0.85, 0.9), 2.0 * k)
	hud.draw_arc(cc, rr * 0.5, 0, TAU, 48, Color(0.75, 0.78, 0.85, 0.35), 1.0 * k)
	for i in 12:
		var a := i * TAU / 12.0
		var d := Vector2(sin(a), -cos(a))
		hud.draw_line(cc + d * rr * 0.88, cc + d * rr, Color(0.8, 0.82, 0.9), 2.0 * k)
	for s in [["N", 0.0], ["E", PI * 0.5], ["S", PI], ["W", PI * 1.5]]:
		var d := Vector2(sin(s[1]), -cos(s[1]))
		_txt(f, cc + d * (rr + 1) + Vector2(-5, 6) * k, s[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
	hud.draw_line(cc, cc + Vector2(-0.35, -1).normalized() * rr * 0.9, Color(0.9, 0.9, 0.95, 0.7), 2.0 * k)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2
	for i in 9:
		var p := cc + Vector2(rng.randf_range(-0.7, 0.7), rng.randf_range(-0.7, 0.7)) * rr
		hud.draw_rect(Rect2(p - Vector2(3, 3) * k, Vector2(6, 6) * k), Color(0.25, 0.5, 1.0) if i < 4 else Color(1.0, 0.25, 0.2))
	hud.draw_circle(cc, 4.0 * k, Color(1, 0.3, 0.25))
	# target marker over the enemy
	if target != null and not cam.is_position_behind(target.global_position):
		var sp := cam.unproject_position(target.global_position) / Vector2(low) * vs
		var d := cam.global_position.distance_to(target.global_position) / 1000.0
		var nm := "Fighter Mk.V"
		_txt(f, sp + Vector2(-60, -58) * k, nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 0.2, 0.15))
		_txt(f, sp + Vector2(-25, -38) * k, "%.2f km" % d, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 0.2, 0.15))
		hud.draw_colored_polygon(PackedVector2Array([sp + Vector2(-8, -30) * k, sp + Vector2(8, -30) * k, sp + Vector2(0, -20) * k]), Color(1, 0.2, 0.15))
	if scene == 2:
		var cx := vs.x * 0.5
		hud.draw_arc(Vector2(cx, vs.y * 0.355), 18 * k, 0, TAU, 32, Color(1, 1, 1, 0.8), 2.0 * k)
		_txt(f, Vector2(30 * k, vs.y - 140 * k), "Player1 (Fighter G-2) shot down Player2 (Fighter Mk.V)", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.5, 0.7, 1.0))
		_txt(f, Vector2(vs.x - 420 * k, vs.y - 50 * k), "Player3 (Fighter D) + Player4 (Fighter A-5)", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1.0, 0.45, 0.4))
	# own plane silhouette (damage view)
	var ic := Vector2(86 * k, vs.y - 70 * k)
	hud.draw_rect(Rect2(ic + Vector2(-60, -5) * k, Vector2(120, 10) * k), Color(0.7, 0.72, 0.75, 0.85))
	hud.draw_rect(Rect2(ic + Vector2(-6, -28) * k, Vector2(12, 64) * k), Color(0.7, 0.72, 0.75, 0.85))
	hud.draw_rect(Rect2(ic + Vector2(-20, 26) * k, Vector2(40, 7) * k), Color(0.7, 0.72, 0.75, 0.85))


# ---------------------------------------------------------------- frame

func _process(_delta: float) -> void:
	RenderingServer.global_shader_parameter_set("cam_pos", cam.global_position)
	RenderingServer.global_shader_parameter_set("cloud_shadow", 0.0)
	if _frame == 2:
		_draw_ribbons()
	hud.queue_redraw()
	_frame += 1
	if shot != "" and _frame == frames:
		var img := get_viewport().get_texture().get_image()
		img.save_png(shot)
		print("screenshot saved: ", shot)
		get_tree().quit()


func _txt(f: Font, pos: Vector2, s: String, al: int, w: float, fs: int, c: Color) -> void:
	hud.draw_string(f, pos + Vector2(2, 2), s, al, w, fs, Color(0, 0, 0, 0.55))
	hud.draw_string(f, pos, s, al, w, fs, c)
