class_name MountainWorld
extends Node3D
## The winter mountain map's world (replaces the islands, city and the
## volumetric clouds while active): a heightmap of snowy ridges around a
## river valley (shaders/mountain_terrain.gdshader), the river
## (shaders/mountain_water.gdshader) and painted cumulus made of lit sphere
## puffs (shaders/cloud_puff.gdshader). height() is the ground under a point
## for collisions and the AI.
## A baked map (assets/maps/<bake>: heightmap, colours, sun shadows and AO
## made offline by tools/bake) is drawn by TerrainLOD and continues mirrored
## past the edges; without one the heightmap is generated here and cached in
## user://cache (the old look).

const VERSION := 2
const SIZE := 36000.0
const HN := 512
const WATER_Y := 60.0
## Valley axis (the river runs along it, towards the sun's azimuth).
const AX := Vector2(-0.5667, -0.8239)

var hmap := PackedFloat32Array()
var hn := HN
var terrain: MeshInstance3D
var lod: TerrainLOD
var baked := false
var water: MeshInstance3D
var clouds: MultiMeshInstance3D
var tmat: ShaderMaterial
var _seed := -1


func build(p_seed: int, bake := "") -> void:
	if p_seed == _seed:
		return
	_seed = p_seed
	var t0 := Time.get_ticks_msec()
	if bake != "" and ResourceLoader.exists("res://assets/maps/%s/height.res" % bake):
		_build_baked(bake)
		_build_clouds()
		print("MountainWorld: baked %s loaded in %d ms" % [bake, Time.get_ticks_msec() - t0])
		return
	_load_or_make_heightmap()
	var img := Image.create_from_data(HN, HN, false, Image.FORMAT_RF, hmap.to_byte_array())
	var ht := ImageTexture.create_from_image(img)
	if terrain == null:
		terrain = MeshInstance3D.new()
		terrain.name = "MountainTerrain"
		var pm := PlaneMesh.new()
		pm.size = Vector2(SIZE, SIZE)
		pm.subdivide_width = HN - 1
		pm.subdivide_depth = HN - 1
		terrain.mesh = pm
		tmat = ShaderMaterial.new()
		tmat.shader = preload("res://shaders/mountain_terrain.gdshader")
		tmat.set_shader_parameter("detail", Stacks.water_nrm_tex)
		tmat.set_shader_parameter("size", SIZE)
		tmat.set_shader_parameter("snowline", 1150.0)
		tmat.set_shader_parameter("fields_h", 330.0)
		tmat.set_shader_parameter("k", 1.3)
		tmat.set_shader_parameter("top_h", 4800.0)
		tmat.set_shader_parameter("winter", true)
		terrain.material_override = tmat
		terrain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		terrain.custom_aabb = AABB(Vector3(-SIZE, -200, -SIZE), Vector3(SIZE * 2, 6000, SIZE * 2))
		add_child(terrain)
		water = MeshInstance3D.new()
		water.name = "River"
		var wm := PlaneMesh.new()
		wm.size = Vector2(SIZE, SIZE)
		water.mesh = wm
		water.position.y = WATER_Y
		var wmat := ShaderMaterial.new()
		wmat.shader = preload("res://shaders/mountain_water.gdshader")
		water.material_override = wmat
		water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(water)
	tmat.set_shader_parameter("hmap", ht)
	_build_clouds()
	print("MountainWorld: built in %d ms" % (Time.get_ticks_msec() - t0))


func _build_baked(bake: String) -> void:
	baked = true
	var dir := "res://assets/maps/%s/" % bake
	var img: Image = load(dir + "height.res")
	hn = img.get_width()
	var ht := ImageTexture.create_from_image(img)
	var f := img.duplicate() as Image
	f.convert(Image.FORMAT_RF)
	hmap = f.get_data().to_float32_array()
	if lod == null:
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/mountain_lod.gdshader")
		m.set_shader_parameter("detail", Stacks.water_nrm_tex)
		m.set_shader_parameter("size", SIZE)
		m.set_shader_parameter("hn", float(hn))
		lod = TerrainLOD.new()
		lod.name = "TerrainLOD"
		lod.setup(SIZE, load(dir + "nodes.res"), m)
		add_child(lod)
		water = MeshInstance3D.new()
		water.name = "River"
		var wm := PlaneMesh.new()
		wm.size = Vector2(SIZE * 3.0, SIZE * 3.0)
		water.mesh = wm
		water.position.y = WATER_Y
		var wmat := ShaderMaterial.new()
		wmat.shader = preload("res://shaders/mountain_water.gdshader")
		water.material_override = wmat
		water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(water)
	var mat := lod.material_override as ShaderMaterial
	mat.set_shader_parameter("hmap", ht)
	mat.set_shader_parameter("albedo", load(dir + "albedo.webp"))
	mat.set_shader_parameter("light", load(dir + "light.webp"))


func _ready() -> void:
	# pick the terrain nodes just before drawing, after every script (and
	# deferred call) has placed the camera for this frame
	RenderingServer.frame_pre_draw.connect(_pre_draw)


func _exit_tree() -> void:
	if RenderingServer.frame_pre_draw.is_connected(_pre_draw):
		RenderingServer.frame_pre_draw.disconnect(_pre_draw)


func _pre_draw() -> void:
	if lod != null and is_visible_in_tree():
		var cam := get_viewport().get_camera_3d()
		if cam != null:
			lod.update(cam)


# ------------------------------------------------------------ heightmap

func river_c(a: float) -> float:
	return 1500.0 * sin(a / 3400.0) + 600.0 * sin(a / 1150.0 + 1.0)


## World point from valley coordinates (a along the river, c across it).
func valley_point(a: float, c: float) -> Vector2:
	return AX * a + Vector2(-AX.y, AX.x) * c


func _load_or_make_heightmap() -> void:
	var path := "user://cache/mountains_v%d_%d.bin" % [VERSION, _seed]
	if FileAccess.file_exists(path):
		var f := FileAccess.open(path, FileAccess.READ)
		if f != null:
			var b := f.get_buffer(HN * HN * 4)
			if b.size() == HN * HN * 4:
				hmap = b.to_float32_array()
				return
	var rn := FastNoiseLite.new()
	rn.seed = _seed
	rn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	rn.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	rn.fractal_octaves = 6
	rn.frequency = 1.0 / 70.0
	var ri := rn.get_image(HN, HN)
	var mn := FastNoiseLite.new()
	mn.seed = _seed + 5
	mn.frequency = 1.0 / 170.0
	mn.fractal_octaves = 2
	var mi := mn.get_image(HN, HN)
	hmap.resize(HN * HN)
	for y in HN:
		for x in HN:
			var wx := (x + 0.5) / HN * SIZE - SIZE * 0.5
			var wz := (y + 0.5) / HN * SIZE - SIZE * 0.5
			var r := ri.get_pixel(x, y).r
			var m := mi.get_pixel(x, y).r
			# broad massifs (m) carved by sharp ridges (r)
			var h := 3600.0 * (0.2 + 0.8 * m * m) * pow(r, 1.25)
			var a := wx * AX.x + wz * AX.y
			var c := -wx * AX.y + wz * AX.x
			var d := absf(c - river_c(a))
			var valley := smoothstep(200.0, 3800.0, d)
			h = lerpf(140.0 + 90.0 * m, h, valley * valley)
			var rw := 150.0 + 80.0 * sin(a / 1700.0)
			if d < rw:
				h = lerpf(20.0, h, smoothstep(rw * 0.6, rw, d))
			hmap[y * HN + x] = h
	DirAccess.make_dir_recursive_absolute("user://cache")
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_buffer(hmap.to_byte_array())


## Ground height under a world point (bilinear, like the GPU).
func height(x: float, z: float) -> float:
	if hmap.is_empty():
		return 0.0
	var u := (x / SIZE + 0.5) * hn - 0.5
	var v := (z / SIZE + 0.5) * hn - 0.5
	if baked:
		# mirrored past the edges, like the drawn terrain
		u = hn - absf(fposmod(u + 0.5, 2.0 * hn) - hn) - 0.5
		v = hn - absf(fposmod(v + 0.5, 2.0 * hn) - hn) - 0.5
	var x0 := clampi(int(floor(u)), 0, hn - 2)
	var y0 := clampi(int(floor(v)), 0, hn - 2)
	var fx := clampf(u - x0, 0.0, 1.0)
	var fy := clampf(v - y0, 0.0, 1.0)
	var a := hmap[y0 * hn + x0]
	var b := hmap[y0 * hn + x0 + 1]
	var c := hmap[(y0 + 1) * hn + x0]
	var d := hmap[(y0 + 1) * hn + x0 + 1]
	return maxf(lerpf(lerpf(a, b, fx), lerpf(c, d, fx), fy), WATER_Y)


# ------------------------------------------------------------ clouds

func _build_clouds() -> void:
	if clouds != null:
		clouds.queue_free()
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed * 7 + 3
	var specs: Array = []
	for c in 120:
		var a := rng.randf() * TAU
		var dist := sqrt(rng.randf()) * 22000.0
		var cx := cos(a) * dist
		var cz := sin(a) * dist
		var base := rng.randf_range(1700.0, 3600.0)
		var w := rng.randf_range(280.0, 820.0)
		var hgt := w * rng.randf_range(0.5, 1.0)
		var centre := Vector3(cx, base + hgt * 0.35, cz)
		# a few big puffs fill the body...
		for i in 10:
			var u := Vector2(rng.randf_range(-0.6, 0.6), rng.randf_range(-0.6, 0.6))
			var r := w * rng.randf_range(0.2, 0.3)
			specs.append([Vector3(cx + u.x * w, base + r * 0.55, cz + u.y * w * 0.7), r, base, hgt, rng.randf(), centre])
		# ...and many smaller ones bubble on its domed surface, the
		# smallest on top (cauliflower)
		var n := int(w / 6.0)
		for i in n:
			var u := Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1))
			if u.length() > 1.0:
				u = u.normalized() * sqrt(rng.randf())
			var top := hgt * sqrt(maxf(1.0 - u.length_squared(), 0.0))
			var y := base + top * rng.randf_range(0.75, 1.0)
			var r := lerpf(w * 0.15, w * 0.06, clampf((y - base) / hgt, 0.0, 1.0)) * rng.randf_range(0.7, 1.25)
			specs.append([Vector3(cx + u.x * w, y - r * 0.2, cz + u.y * w * 0.7), r, base, hgt, rng.randf(), centre])
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.use_colors = true
	mm.mesh = QuadMesh.new()
	mm.instance_count = specs.size()
	for i in specs.size():
		var sp: Array = specs[i]
		var cc: Vector3 = sp[5]
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, sp[0]))
		mm.set_instance_custom_data(i, Color(sp[1], sp[2], sp[4], sp[3]))
		mm.set_instance_color(i, Color(cc.x, cc.y, cc.z, 1.0))
	clouds = MultiMeshInstance3D.new()
	clouds.name = "PuffClouds"
	clouds.multimesh = mm
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/cloud_puff.gdshader")
	clouds.material_override = m
	clouds.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	clouds.custom_aabb = AABB(Vector3(-1e6, -1e5, -1e6), Vector3(2e6, 2e5, 2e6))
	add_child(clouds)
