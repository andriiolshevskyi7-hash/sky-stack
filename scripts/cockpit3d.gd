class_name Cockpit3D
extends Node
## The cockpit of the propeller fighter: a painted 360-degree panorama of
## its inside (assets/cockpit/panorama.png, tools/make_cockpit_panorama.py)
## on a sphere round the pilot's eye, its glass cut out; through the glass
## the plane's own model (PlaneModel, placed so the pilot's eye sits at
## EYE): its cowling, wings and tail; the stick in 3D in front of it all,
## following the input. Rendered into its own viewport
## (same size as the world view, near plane 2 cm) that the post shader lays
## over the world. True perspective: the tub is wide at the shoulders and
## narrows to the nose, side consoles run forward at an angle, the sloped
## instrument panel sits back under an overhanging glareshield, the canopy
## bow arcs overhead, the HUD combiner stands on two posts above the keypad,
## the stick moves between the pilot's knees, the throttle lever on the left
## console follows the throttle. The camera is the pilot's head: it turns
## with the head look (GameCamera.look) and moves a little with G, roll rate,
## turbulence and shake, so the cockpit shows parallax and depth.
##
## Units: metres, eye at the origin, -Z forward, +Y up, +X right.

var game: Node
var active := false
var vp: SubViewport
var cam: Camera3D
var canvas_vp: SubViewport
var art_static: CockpitArt
var art_dyn: CockpitArt
var mat: ShaderMaterial
var glass_mat: StandardMaterial3D
var _body: MeshInstance3D
var _glass: MeshInstance3D
var _stick: MeshInstance3D
var _thr: MeshInstance3D
var _root: Node3D
var pano_mat: ShaderMaterial
var prop_mat: ShaderMaterial
var _props: MeshInstance3D
var _model: PlaneModel

# style (read by CockpitArt)
var cls := -1
var tier := 1
var slots: Array = []
var pc: Array = [] # panel paint 0..4 (dimmed at night)
var ac: Array = [] # frame / glareshield metal 0..2
var suit := Color("5b6246")
var glow := Color(0.35, 1.0, 0.5)
var night_q := 0.0
var _plane := -2
var _static_key := ""
var _head := Vector3.ZERO
var _head_v := Vector3.ZERO
var _t := 0.0
## HUD combiner glass corners (cockpit space) for the overlay projection.
var hud_quad: PackedVector3Array

const CLASS := [
	{"panel": ["262a31", "6f7681", "878e99", "a3aab4", "c9ced6"], "arch": ["15171b", "2c2f36", "5a5f69"], "suit": "a68d63",
		"glow": Color(0.35, 1.0, 0.5), "wf": 0.54, "wb": 0.62, "bow": 0.012},
	{"panel": ["0d0e11", "1d1f24", "2b2e35", "3f434b", "666c78"], "arch": ["0b0c0e", "1f2125", "43474f"], "suit": "5b6246",
		"glow": Color(0.4, 1.0, 0.75), "wf": 0.58, "wb": 0.68, "bow": 0.014},
	{"panel": ["101109", "20221a", "2e3125", "454936", "6c715a"], "arch": ["0d0e0a", "23251d", "4b4f40"], "suit": "4f5a3c",
		"glow": Color(1.0, 0.72, 0.3), "wf": 0.56, "wb": 0.66, "bow": 0.016},
]

const Z_PT := -0.74
const Z_PB := -0.64
const Y_PT := -0.205
const Y_PB := -0.5
const PT_HW := 0.52
const PB_HW := 0.36
const SILL_Y := -0.19
const BOW_Z := -0.4 # front canopy bow: where it leaves the sills
const BOW_OUT := 0.14 # bow runs this far outside the tub walls
const BOW_H := 0.6
## The panorama: its file, size, the row at eye level (the gunsight's
## glass centre), degrees a pixel; places on it (pixels) that the 3D parts
## line up with.
const PANO := "res://assets/cockpit/panorama.png"
const PANO_SIZE := Vector2(2576, 1104)
const PANO_ROW0 := 432.0
const PANO_DEG := 360.0 / 2576.0
const PANO_SIGHT := Rect2(1236, 408, 102, 48) # the gunsight's glass
const PANO_LIP := Vector2(1288, 498) # the coaming's top over the panel
const PANO_STICK_TOP := Vector2(1284, 812)
const PANO_STICK_BASE := Vector2(1284, 1035)
## The pilot's eye in the plane model's frame (as GameCamera's cockpit view).
const EYE := Vector3(0.0, 1.49, -1.63)
const STEEL := Color(0.4, 0.46, 0.5)
const GRIP := Color(0.16, 0.13, 0.12)
const BOOT := Color(0.36, 0.25, 0.17)


func _ready() -> void:
	canvas_vp = SubViewport.new()
	canvas_vp.size = CockpitArt.SIZE
	canvas_vp.transparent_bg = true
	canvas_vp.disable_3d = true
	canvas_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	canvas_vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	add_child(canvas_vp)
	art_static = CockpitArt.new()
	art_static.mode = CockpitArt.STATIC
	art_static.owner3d = self
	canvas_vp.add_child(art_static)
	art_dyn = CockpitArt.new()
	art_dyn.mode = CockpitArt.DYNAMIC
	art_dyn.owner3d = self
	canvas_vp.add_child(art_dyn)

	vp = SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_DISABLED
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	vp.positional_shadow_atlas_size = 0
	vp.audio_listener_enable_3d = false
	add_child(vp)
	cam = Camera3D.new()
	cam.near = 0.02
	cam.far = 14.0 # (the plane's tail)
	cam.current = true
	vp.add_child(cam)
	_root = Node3D.new()
	vp.add_child(_root)

	mat = ShaderMaterial.new()
	mat.shader = preload("res://shaders/cockpit.gdshader")
	mat.set_shader_parameter("tex", canvas_vp.get_texture())
	glass_mat = StandardMaterial3D.new()
	glass_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	glass_mat.albedo_color = Color(0.85, 0.95, 0.9, 0.035)
	pano_mat = ShaderMaterial.new()
	pano_mat.shader = preload("res://shaders/cockpit_pano.gdshader")
	pano_mat.set_shader_parameter("pano", load(PANO))
	pano_mat.set_shader_parameter("horizon_row", PANO_ROW0)
	pano_mat.set_shader_parameter("deg_px", PANO_DEG)
	pano_mat.set_shader_parameter("size", PANO_SIZE)
	prop_mat = ShaderMaterial.new()
	prop_mat.shader = preload("res://shaders/cockpit_prop.gdshader")
	prop_mat.render_priority = 1
	_body = MeshInstance3D.new()
	_body.material_override = pano_mat
	_root.add_child(_body)
	_props = MeshInstance3D.new()
	_props.material_override = prop_mat
	_root.add_child(_props)
	_glass = MeshInstance3D.new()
	_glass.material_override = glass_mat
	_root.add_child(_glass)
	_stick = MeshInstance3D.new()
	_stick.material_override = prop_mat
	_root.add_child(_stick)
	_thr = MeshInstance3D.new()
	_thr.material_override = prop_mat
	_root.add_child(_thr)


## Resize with the world's render.
func set_size(s: Vector2i) -> void:
	if vp.size != s:
		vp.size = s


func texture() -> Texture2D:
	return vp.get_texture()


# ------------------------------------------------------------------ style

func _style(pi: int) -> void:
	_plane = pi
	var d: Dictionary = Planes.LIST[maxi(pi, 0)]
	cls = int(d["branch"])
	tier = int(d["tier"])
	var c: Dictionary = CLASS[cls]
	glow = c["glow"]
	suit = Color(c["suit"])
	slots = [] # (no displays: the panorama's gauges are painted)
	_build(c)
	_static_key = ""


func _paint(nq: float) -> void:
	var c: Dictionary = CLASS[maxi(cls, 0)]
	var k := lerpf(1.0, 0.4, nq)
	pc.clear()
	for h: String in c["panel"]:
		var col := Color(h) * k
		col.a = 1.0
		pc.append(col)
	ac.clear()
	for h: String in c["arch"]:
		var col := Color(h) * k
		col.a = 1.0
		ac.append(col)
	suit = Color(c["suit"]) * lerpf(1.0, 0.55, nq)
	suit.a = 1.0


# ------------------------------------------------------------------ geometry

var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _uv := PackedVector2Array()
var _c := PackedColorArray()
var _i := PackedInt32Array()


func _begin() -> void:
	_v = PackedVector3Array()
	_n = PackedVector3Array()
	_uv = PackedVector2Array()
	_c = PackedColorArray()
	_i = PackedInt32Array()


func _commit() -> ArrayMesh:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = _v
	arr[Mesh.ARRAY_NORMAL] = _n
	arr[Mesh.ARRAY_TEX_UV] = _uv
	arr[Mesh.ARRAY_COLOR] = _c
	arr[Mesh.ARRAY_INDEX] = _i
	var m := ArrayMesh.new()
	if not _v.is_empty():
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


## Quad a (top-left) b (top-right) c (bottom-right) d (bottom-left) mapped to
## atlas region `reg` (pixels; sub = part of it, 0..1). lit = false: emissive.
func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, reg: Rect2, lit: bool = true, tint: Color = Color.WHITE, sub: Rect2 = Rect2(0, 0, 1, 1)) -> void:
	var o := _v.size()
	var nrm := (d - a).cross(b - a)
	if nrm.length_squared() < 1e-12:
		nrm = (c - b).cross(a - b)
	nrm = nrm.normalized()
	var inv := Vector2(1.0 / CockpitArt.SIZE.x, 1.0 / CockpitArt.SIZE.y)
	var r0 := reg.position + reg.size * sub.position
	var r1 := reg.position + reg.size * sub.end
	var uvs := [Vector2(r0.x, r0.y), Vector2(r1.x, r0.y), Vector2(r1.x, r1.y), Vector2(r0.x, r1.y)]
	for p in [a, b, c, d]:
		_v.append(p)
		_n.append(nrm)
	for u: Vector2 in uvs:
		_uv.append(u * inv)
	var col := Color(tint.r, tint.g, tint.b, 1.0 if lit else 0.0)
	for k in 4:
		_c.append(col)
	_i.append_array(PackedInt32Array([o, o + 1, o + 2, o, o + 2, o + 3]))


## Square-section bar from p0 to p1 (w across, h along `up`).
func bar(p0: Vector3, p1: Vector3, w: float, h: float, up: Vector3, reg: Rect2, tint: Color = Color.WHITE) -> void:
	var ax := (p1 - p0).normalized()
	var side := ax.cross(up).normalized() * w * 0.5
	var u := side.cross(ax).normalized() * h * 0.5
	var corners := [u + side, u - side, -u - side, -u + side]
	for k in 4:
		var c0: Vector3 = corners[k]
		var c1: Vector3 = corners[(k + 1) % 4]
		quad(p0 + c0, p0 + c1, p1 + c1, p1 + c0, reg, true, tint)


## Tube with an octagonal section along points (legs).
func tube(pts: Array, radii: Array, reg: Rect2) -> void:
	var seg := 12
	for j in range(pts.size() - 1):
		var a0: Vector3 = pts[j]
		var a1: Vector3 = pts[j + 1]
		var ax := (a1 - a0).normalized()
		var s := ax.cross(Vector3.UP)
		if s.length_squared() < 1e-6:
			s = ax.cross(Vector3.FORWARD)
		s = s.normalized()
		var u := s.cross(ax).normalized()
		for k in seg:
			var t0 := TAU * k / seg
			var t1 := TAU * (k + 1) / seg
			var d0 := s * cos(t0) + u * sin(t0)
			var d1 := s * cos(t1) + u * sin(t1)
			var r0: float = radii[j]
			var r1: float = radii[j + 1]
			quad(a0 + d0 * r0, a0 + d1 * r0, a1 + d1 * r1, a1 + d0 * r1, reg, true, Color.WHITE,
				Rect2(float(k) / seg, float(j) / (pts.size() - 1), 1.0 / seg, 1.0 / (pts.size() - 1)))


## Point on the instrument panel face for panel-texture pixel (u, v).
func panel_pt(u: float, v: float, lift: float = 0.0) -> Vector3:
	var su := u / CockpitArt.R["panel"].size.x
	var sv := v / CockpitArt.R["panel"].size.y
	var top := Vector3(lerpf(-PT_HW, PT_HW, su), Y_PT, Z_PT)
	var bot := Vector3(lerpf(-PB_HW, PB_HW, su), Y_PB, Z_PB)
	var p := top.lerp(bot, sv)
	var nrm := Vector3(0, 0.3, 1).normalized()
	return p + nrm * lift


func _panel_rect(r: Rect2, reg: Rect2, lit: bool, lift: float) -> void:
	quad(panel_pt(r.position.x, r.position.y, lift), panel_pt(r.end.x, r.position.y, lift),
		panel_pt(r.end.x, r.end.y, lift), panel_pt(r.position.x, r.end.y, lift), reg, lit)


## Direction from the eye of a panorama pixel.
static func pano_dir(px: Vector2) -> Vector3:
	var yaw := (px.x / PANO_SIZE.x - 0.5) * TAU
	var el := deg_to_rad((PANO_ROW0 - px.y) * PANO_DEG)
	return Vector3(sin(yaw) * cos(el), sin(el), -cos(yaw) * cos(el))


func _build(_c: Dictionary) -> void:
	# the panorama's sphere (the shader samples it by direction)
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 48
	sphere.rings = 24
	_body.mesh = sphere
	# the gunsight's glass, just inside the sphere (the HUD ring is drawn there)
	var r := PANO_SIGHT
	hud_quad = PackedVector3Array([pano_dir(r.position) * 0.98, pano_dir(Vector2(r.end.x, r.position.y)) * 0.98,
		pano_dir(r.end) * 0.98, pano_dir(Vector2(r.position.x, r.end.y)) * 0.98])
	_begin()
	quad(hud_quad[0], hud_quad[1], hud_quad[2], hud_quad[3], CockpitArt.R["glass"], false)
	_glass.mesh = _commit()
	# outside, through the glass: the plane's own model round the eye
	var d: Dictionary = Planes.LIST[maxi(_plane, 0)]
	if _model == null:
		_model = PlaneModel.new().setup(0)
		_root.add_child(_model)
	_model.team = game.jet.team if game != null and game.jet != null else 0
	_model.set_kind(String(d.get("model", "tourer")))
	_model.basis = Basis.IDENTITY.scaled(Vector3.ONE * PlaneModel.SCALE)
	_model.position = -PlaneModel.local(EYE)
	_props.mesh = ArrayMesh.new()
	# the stick, standing where the painted one stood: a steel column, the
	# leather boot, a dark grip, a ring on top (pivots at its foot)
	var base := pano_dir(PANO_STICK_BASE) * 0.86
	var top := pano_dir(PANO_STICK_TOP) * 0.74
	var up := top - base
	_begin()
	bar(Vector3.ZERO, up * 0.72, 0.026, 0.026, Vector3(0, 0, 1), CockpitArt.R["glass"], STEEL)
	bar(Vector3.ZERO, up * 0.16, 0.085, 0.085, Vector3(0, 0, 1), CockpitArt.R["glass"], BOOT)
	bar(up * 0.7, up * 0.97, 0.038, 0.042, Vector3(0, 0, 1), CockpitArt.R["glass"], GRIP)
	bar(up * 1.0 + Vector3(-0.03, 0, 0), up * 1.0 + Vector3(0.03, 0, 0), 0.02, 0.022, Vector3(0, 0, 1), CockpitArt.R["glass"], STEEL)
	_stick.mesh = _commit()
	_stick.position = base
	# (the throttle is painted on the left console)
	_thr.mesh = ArrayMesh.new()


func _bow_pt(w: float, y0: float, z0: float, hgt: float, back: float, th: float) -> Vector3:
	return Vector3(-cos(th) * w, y0 + hgt * sin(th), z0 + back * sin(th))


## Canopy bow: an arc from one sill over the head to the other.
func _bow(w: float, y0: float, z0: float, hgt: float, back: float, t: float, reg: Rect2) -> void:
	var n := 18
	for k in n:
		var th0 := PI * k / n
		var th1 := PI * (k + 1) / n
		var p0 := _bow_pt(w, y0, z0, hgt, back, th0)
		var p1 := _bow_pt(w, y0, z0, hgt, back, th1)
		var mid := (p0 + p1) * 0.5
		var inward := Vector3(-mid.x, -(mid.y - y0), 0).normalized()
		bar(p0, p1, 0.014, t, inward, reg)


# ------------------------------------------------------------------ per frame

func update(delta: float, alpha: float) -> void:
	var was := active
	active = alpha > 0.01 and game != null and game.jet != null
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED
	canvas_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED # (the panorama replaced the drawn atlas)
	if not active:
		return
	var jet: Jet = game.jet
	if jet.plane != _plane:
		_style(jet.plane)
	var dn = game.daynight
	var nt: float = dn.night if dn != null else 0.0
	var nq := snappedf(nt, 0.1)
	if nq != night_q or _static_key == "" or not was:
		night_q = nq
		_paint(nq)
		_static_key = "%d_%.1f" % [_plane, nq]
		art_static.queue_redraw()
	# lighting: the sun and the ambient seen from inside the plane
	var b: Basis = jet.visual_basis()
	var sw: Vector3 = dn.sun_dir() if dn != null else Vector3(0.3, 0.8, 0.3).normalized()
	mat.set_shader_parameter("sun_dir", b.inverse() * sw)
	mat.set_shader_parameter("sun_k", (1.0 - nt) * 0.85)
	var amb: Color = dn.amb_color if dn != null else Color.WHITE
	mat.set_shader_parameter("amb_col", Vector3(amb.r, amb.g, amb.b) * lerpf(0.75, 0.55, nt))
	mat.set_shader_parameter("night", nt)
	mat.set_shader_parameter("glow_col", Vector3(glow.r, glow.g, glow.b))
	mat.set_shader_parameter("flash", 0.0)
	for m: ShaderMaterial in [pano_mat, prop_mat]:
		m.set_shader_parameter("night", nt)
		m.set_shader_parameter("amb_col", Vector3(amb.r, amb.g, amb.b))
		m.set_shader_parameter("flash", 0.0)
	prop_mat.set_shader_parameter("sun_dir", b.inverse() * sw)
	prop_mat.set_shader_parameter("sun_k", 1.0 - nt)
	glass_mat.albedo_color = Color(0.8, 0.95, 0.85, 0.12 + 0.04 * nt) # (the gunsight's tinted glass)
	# head: sinks under G, leans against the roll, shakes in turbulence
	_t += delta
	var gc: GameCamera = game.cam
	var target := Vector3(clampf(-jet._roll_rate * 0.012, -0.03, 0.03), clampf(-(jet.g_load - 1.0) * 0.006, -0.045, 0.02), 0.0)
	var turb := 0.0015 + 0.004 * clampf(jet.speed / 250.0, 0.0, 1.0) * (1.0 if jet.position.y < 300.0 else 0.4)
	target += Vector3(sin(_t * 13.1) * turb, sin(_t * 17.3 + 1.3) * turb, 0)
	target += Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * gc.shake * 0.002
	_head_v += (target - _head) * 140.0 * delta
	_head_v *= exp(-delta * 16.0)
	_head += _head_v * delta
	var look: Vector2 = gc.look
	# (the head turns the cockpit with the world, GameCamera.head_basis; the
	# rattle shakes the cockpit alone)
	cam.transform = Transform3D(Basis(Vector3.UP, look.x) * Basis(Vector3.RIGHT, look.y) * gc.head_basis * gc.rattle_basis, _head + Basis(Vector3.UP, look.x) * Vector3(0, 0, 0.02))
	cam.fov = gc.fov
	# stick and throttle follow the controls
	var st: Vector2 = jet._stick()
	_stick.basis = Basis(Vector3.RIGHT, -st.y * 0.22) * Basis(Vector3.BACK, -st.x * 0.28)
	_thr.position = Vector3(-0.42, -0.32, lerpf(0.05, -0.3, jet.throttle))


## Screen rect (render pixels) of the HUD combiner glass, and the boresight
## (the plane's nose at infinity) - for the HUD symbology overlay.
func hud_screen() -> Array:
	var pts: Array[Vector2] = []
	if hud_quad.size() < 4:
		return [Rect2(), Vector2.INF]
	for p in hud_quad:
		if cam.is_position_behind(p):
			return [Rect2(), Vector2.INF]
		pts.append(cam.unproject_position(p))
	var r := Rect2(pts[0], Vector2.ZERO)
	for p in pts:
		r = r.expand(p)
	# the boresight is where the rounds go (the nose's real heading, which
	# the painted cockpit's own axis can be off by a few degrees in a turn)
	var wc: Camera3D = game.cam
	var nose: Vector3 = game.jet.position + game.jet.forward3() * 1500.0
	var bs := Vector2.INF if wc.is_position_behind(nose) else wc.unproject_position(nose)
	return [r, bs]


## Screen y of the glareshield lip at the screen centre (helmet symbology
## is hidden below it).
func lip_y() -> float:
	var p := pano_dir(PANO_LIP)
	if cam.is_position_behind(p):
		return 1e9
	return cam.unproject_position(p).y
