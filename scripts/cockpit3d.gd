class_name Cockpit3D
extends Node
## The cockpit of the propeller fighter as low-poly 3D geometry around the
## pilot's eye: the painted instrument panel (assets/cockpit/panel.png, its
## own mesh), the rest textured by CockpitArt, rendered into its own viewport
## (same size as the world view, near plane 2 cm) that the post shader lays
## over the world. True perspective: the tub is wide at the shoulders and
## narrows to the nose, side consoles run forward at an angle, the sloped
## instrument panel sits back under an overhanging glareshield, the canopy
## bow arcs overhead, the HUD combiner stands on two posts above the keypad,
## the stick moves between the pilot's knees, the throttle lever on the left
## console follows the throttle. Ahead: the reflector gunsight on the
## coaming (its glass is where the HUD overlay draws), the raked windscreen
## posts up to the canopy bow, the red cowling running down to the engine. The camera is the pilot's head: it turns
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
var _panel: MeshInstance3D
var panel_mat: ShaderMaterial
var _glass: MeshInstance3D
var _stick: MeshInstance3D
var _thr: MeshInstance3D
var _root: Node3D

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
	{"panel": ["262c1d", "434c31", "56603f", "707b52", "98a27a"], "arch": ["1a2129", "4b5550", "77817a"], "suit": "6e5238",
		"glow": Color(1.0, 0.72, 0.3), "wf": 0.5, "wb": 0.56, "bow": 0.026},
	{"panel": ["0d0e11", "1d1f24", "2b2e35", "3f434b", "666c78"], "arch": ["0b0c0e", "1f2125", "43474f"], "suit": "5b6246",
		"glow": Color(0.4, 1.0, 0.75), "wf": 0.58, "wb": 0.68, "bow": 0.014},
	{"panel": ["101109", "20221a", "2e3125", "454936", "6c715a"], "arch": ["0d0e0a", "23251d", "4b4f40"], "suit": "4f5a3c",
		"glow": Color(1.0, 0.72, 0.3), "wf": 0.56, "wb": 0.66, "bow": 0.016},
]

## The instrument panel (flat: the picture undistorted, 2.33 : 1).
const Z_PT := -0.73
const Z_PB := -0.69
const Y_PT := -0.15
const Y_PB := -0.51
const PT_HW := 0.42
const PB_HW := 0.42
const SILL_Y := -0.31 # the sill rolls along the tub's top
const WALL_F := 0.56 # tub half-width at the panel ...
const WALL_B := 0.6 # ... and behind the seat
const PANEL := "res://assets/cockpit/panel.png"
const PAINT := "res://assets/cockpit/paint.png"
## The painted atlas (tools/make_cockpit_paint.py: keep in step with REG).
const PAINT_SIZE := Vector2(1024, 1024)
const P := {
	"wall": Rect2(0, 0, 512, 512), "frame": Rect2(512, 0, 512, 128), "leather": Rect2(512, 128, 512, 128),
	"coaming": Rect2(512, 256, 512, 128), "cowl": Rect2(512, 384, 512, 128), "khaki": Rect2(0, 512, 256, 256),
	"seat": Rect2(256, 512, 256, 256), "steel": Rect2(512, 512, 256, 256), "grip": Rect2(768, 512, 256, 256),
	"wing": Rect2(0, 768, 512, 256), "glass": Rect2(512, 768, 64, 64), "brass": Rect2(576, 768, 128, 128),
	"console": Rect2(768, 768, 256, 256),
}
## The windscreen arch: from the coaming's ends over the head.
const ARCH_W := 0.56
const ARCH_Z := -0.66
const ARCH_H := 0.8
const ARCH_BACK := 0.3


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
	cam.far = 6.0
	cam.current = true
	vp.add_child(cam)
	_root = Node3D.new()
	vp.add_child(_root)

	mat = ShaderMaterial.new()
	mat.shader = preload("res://shaders/cockpit.gdshader")
	mat.set_shader_parameter("tex", canvas_vp.get_texture())
	mat.set_shader_parameter("paint", load(PAINT))
	mat.set_shader_parameter("use_paint", true)
	glass_mat = StandardMaterial3D.new()
	glass_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	glass_mat.albedo_color = Color(0.85, 0.95, 0.9, 0.035)
	_body = MeshInstance3D.new()
	_body.material_override = mat
	_root.add_child(_body)
	panel_mat = mat.duplicate()
	panel_mat.set_shader_parameter("paint", load(PANEL))
	panel_mat.set_shader_parameter("use_paint", true)
	_panel = MeshInstance3D.new()
	_panel.material_override = panel_mat
	_root.add_child(_panel)
	_glass = MeshInstance3D.new()
	_glass.material_override = glass_mat
	_root.add_child(_glass)
	_stick = MeshInstance3D.new()
	_stick.material_override = mat
	_root.add_child(_stick)
	_thr = MeshInstance3D.new()
	_thr.material_override = mat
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
	slots = [] # (no displays: round gauges painted on the panel)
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
	var inv := Vector2(1.0 / PAINT_SIZE.x, 1.0 / PAINT_SIZE.y)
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
## along: the texture's u runs along the bar (a strip, e.g. a rivet row),
## sub: the part of the region this bar shows.
func bar(p0: Vector3, p1: Vector3, w: float, h: float, up: Vector3, reg: Rect2, tint: Color = Color.WHITE, along := false, sub := Rect2(0, 0, 1, 1)) -> void:
	var ax := (p1 - p0).normalized()
	var side := ax.cross(up).normalized() * w * 0.5
	var u := side.cross(ax).normalized() * h * 0.5
	var corners := [u + side, u - side, -u - side, -u + side]
	for k in 4:
		var c0: Vector3 = corners[k]
		var c1: Vector3 = corners[(k + 1) % 4]
		if along:
			quad(p0 + c0, p1 + c0, p1 + c1, p0 + c1, reg, true, tint, sub)
		else:
			quad(p0 + c0, p0 + c1, p1 + c1, p1 + c0, reg, true, tint, sub)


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


func _build(_c: Dictionary) -> void:
	# the painted instrument panel: its own mesh (UV 0..1 over the picture)
	_begin()
	quad(Vector3(-PT_HW, Y_PT, Z_PT), Vector3(PT_HW, Y_PT, Z_PT), Vector3(PB_HW, Y_PB, Z_PB), Vector3(-PB_HW, Y_PB, Z_PB), Rect2(Vector2.ZERO, PAINT_SIZE))
	_panel.mesh = _commit()
	_begin()
	# under the panel: the olive bulkhead down to the floor
	quad(Vector3(-PB_HW, Y_PB, Z_PB), Vector3(PB_HW, Y_PB, Z_PB), Vector3(0.34, -0.95, -0.62), Vector3(-0.34, -0.95, -0.62), P["wall"], true, Color(0.8, 0.8, 0.8))
	# side panels from the panel's edges to the tub walls
	for sx in [-1.0, 1.0]:
		var pt := Vector3(sx * PT_HW, Y_PT, Z_PT)
		var pb := Vector3(sx * PB_HW, Y_PB, Z_PB)
		var wt := Vector3(sx * WALL_F, SILL_Y, -0.68)
		var wbm := Vector3(sx * WALL_F, -0.95, -0.62)
		var pbm := Vector3(sx * 0.34, -0.95, -0.62)
		if sx < 0:
			quad(wt, pt, pb, wbm, P["wall"], true, Color.WHITE, Rect2(0, 0, 0.3, 1))
			quad(wbm, pb, pbm, wbm, P["wall"], true, Color(0.8, 0.8, 0.8), Rect2(0, 0, 0.3, 1))
		else:
			quad(pt, wt, wbm, pb, P["wall"], true, Color.WHITE, Rect2(0.7, 0, 0.3, 1))
			quad(pb, wbm, wbm, pbm, P["wall"], true, Color(0.8, 0.8, 0.8), Rect2(0.7, 0, 0.3, 1))
	_coaming()
	_gunsight()
	_cowling()
	# the tub walls, the leather sill rolls on top, the consoles
	for sx in [-1.0, 1.0]:
		var wf := Vector3(sx * WALL_F, SILL_Y, -0.7)
		var wb := Vector3(sx * WALL_B, SILL_Y, 0.5)
		var flo := Vector3(0, -1.0 - SILL_Y, 0)
		if sx < 0:
			quad(wb, wf, wf + flo, wb + flo, P["wall"])
		else:
			quad(wf, wb, wb + flo, wf + flo, P["wall"])
		tube([wf + Vector3(-sx * 0.02, 0.03, 0.04), wb + Vector3(-sx * 0.02, 0.03, 0.0)], [0.05, 0.05], P["leather"])
		# console: top (u across, v along), inner and front faces
		var ci0 := Vector3(sx * 0.27, -0.46, -0.58)
		var ci1 := Vector3(sx * 0.27, -0.47, 0.35)
		var co0 := Vector3(sx * (WALL_F - 0.01), -0.44, -0.6)
		var co1 := Vector3(sx * (WALL_B - 0.01), -0.45, 0.35)
		quad(ci0, co0, co1, ci1, P["console"])
		quad(ci0, ci1, ci1 + Vector3(0, -0.5, 0), ci0 + Vector3(0, -0.5, 0), P["wall"], true, Color(0.7, 0.7, 0.7))
		quad(co0, ci0, ci0 + Vector3(0, -0.5, 0), co0 + Vector3(0, -0.5, 0), P["wall"], true, Color(0.8, 0.8, 0.8))
		# the wing root seen over the sill, looking out
		quad(Vector3(sx * 0.7, -0.62, -1.3), Vector3(sx * 4.6, -0.5, -0.9), Vector3(sx * 4.6, -0.5, 0.0), Vector3(sx * 0.7, -0.62, 0.5), P["wing"])
	# the throttle quadrant on the left console (the lever is _thr)
	var q := Vector3(-0.43, -0.5, -0.36)
	quad(q + Vector3(-0.035, 0.09, -0.16), q + Vector3(0.035, 0.09, -0.16), q + Vector3(0.035, 0.09, 0.14), q + Vector3(-0.035, 0.09, 0.14), P["steel"])
	for sx in [-1.0, 1.0]:
		quad(q + Vector3(sx * 0.035, 0.09, -0.16), q + Vector3(sx * 0.035, 0.09, 0.14), q + Vector3(sx * 0.035, 0.0, 0.14), q + Vector3(sx * 0.035, 0.0, -0.16), P["steel"], true, Color(0.8, 0.8, 0.8))
	# canopy: the windscreen arch, the rear bow, two rails over the head
	_bow(ARCH_W, SILL_Y + 0.01, ARCH_Z, ARCH_H, ARCH_BACK, 0.024, P["frame"])
	_bow(WALL_B + 0.02, SILL_Y, 0.42, 0.72, 0.06, 0.024, P["frame"])
	for th in [PI * 0.32, PI * 0.68]:
		bar(_bow_pt(ARCH_W, SILL_Y + 0.01, ARCH_Z, ARCH_H, ARCH_BACK, th), _bow_pt(WALL_B + 0.02, SILL_Y, 0.42, 0.72, 0.06, th), 0.022, 0.018, Vector3(0, 1, 0), P["frame"], Color.WHITE, true)
	# legs: thighs to the knees, shins under the panel
	for sx in [-1.0, 1.0]:
		var hip := Vector3(sx * 0.13, -0.66, 0.12)
		var knee := Vector3(sx * 0.19, -0.42, -0.42)
		var ankle := Vector3(sx * 0.18, -0.98, -0.56)
		tube([hip, hip.lerp(knee, 0.5), knee.lerp(hip, 0.15), knee + Vector3(0, 0.004, -0.025), knee + Vector3(0, -0.045, -0.05), knee.lerp(ankle, 0.4), ankle],
			[0.078, 0.07, 0.058, 0.06, 0.054, 0.05, 0.046], P["khaki"])
	# the seat's back and headrest behind the pilot
	quad(Vector3(-0.19, 0.22, 0.25), Vector3(0.19, 0.22, 0.25), Vector3(0.19, -0.3, 0.27), Vector3(-0.19, -0.3, 0.27), P["seat"])
	for sx in [-1.0, 1.0]:
		quad(Vector3(sx * 0.21, 0.12, 0.27), Vector3(sx * 0.21, 0.12, 0.2), Vector3(sx * 0.25, -0.6, 0.16), Vector3(sx * 0.25, -0.6, 0.28), P["steel"], true, Color(0.6, 0.6, 0.6))
	_body.mesh = _commit()
	# the gunsight's glass (transparent)
	_begin()
	quad(hud_quad[0], hud_quad[1], hud_quad[2], hud_quad[3], P["glass"], false)
	_glass.mesh = _commit()
	# stick (pivots at the floor): a steel column, the brown grip, a ring top
	_begin()
	var g0 := Vector3(0, 0.27, -0.02)
	bar(Vector3.ZERO, g0, 0.026, 0.026, Vector3(0, 0, 1), P["steel"])
	bar(Vector3(0, 0.01, 0), Vector3(0, 0.08, 0), 0.08, 0.08, Vector3(0, 0, 1), P["seat"], Color(0.6, 0.6, 0.6)) # leather boot
	bar(g0, g0 + Vector3(0, 0.12, -0.012), 0.04, 0.046, Vector3(0, 0, 1), P["grip"])
	bar(g0 + Vector3(-0.035, 0.13, -0.014), g0 + Vector3(0.035, 0.13, -0.014), 0.016, 0.02, Vector3(0, 0, 1), P["steel"])
	bar(g0 + Vector3(0, 0.07, -0.03), g0 + Vector3(0, 0.07, -0.05), 0.012, 0.02, Vector3(0, 1, 0), P["cowl"]) # trigger
	_stick.mesh = _commit()
	_stick.position = Vector3(0, -0.66, -0.43)
	# throttle lever: a steel arm, a red knob
	_begin()
	bar(Vector3.ZERO, Vector3(0, 0.1, -0.02), 0.012, 0.012, Vector3(0, 0, 1), P["steel"])
	bar(Vector3(-0.03, 0.1, -0.02), Vector3(0.012, 0.1, -0.02), 0.024, 0.024, Vector3(0, 0, 1), P["cowl"])
	_thr.mesh = _commit()


## The coaming: a navy hood over the panel, arched down to the sills, with a
## rolled leather lip towards the pilot.
func _coaming() -> void:
	var segs := 14
	for k in segs:
		var u0 := lerpf(-1.0, 1.0, float(k) / segs)
		var u1 := lerpf(-1.0, 1.0, float(k + 1) / segs)
		var f0 := _coam(u0, true)
		var f1 := _coam(u1, true)
		var n0 := _coam(u0, false)
		var n1 := _coam(u1, false)
		var su := Rect2(float(k) / segs, 0, 1.0 / segs, 1)
		quad(f0, f1, n1, n0, P["coaming"], true, Color.WHITE, su)
		tube([n0 + Vector3(0, -0.012, 0.0), n1 + Vector3(0, -0.012, 0.0)], [0.02, 0.02], P["leather"])
		# under side, back to the panel's top edge (dark)
		var p0 := Vector3(clampf(u0 * ARCH_W, -PT_HW, PT_HW), Y_PT, Z_PT)
		var p1 := Vector3(clampf(u1 * ARCH_W, -PT_HW, PT_HW), Y_PT, Z_PT)
		quad(n0 + Vector3(0, -0.03, 0), n1 + Vector3(0, -0.03, 0), p1, p0, P["coaming"], true, Color(0.35, 0.35, 0.35), su)


## A point of the coaming at u (-1..1 across): its front edge or its lip.
func _coam(u: float, front: bool) -> Vector3:
	# (level over the panel, falling to the sills past its edges)
	var fall := smoothstep(0.72, 1.0, absf(u))
	if front:
		return Vector3(u * (ARCH_W + 0.04), -0.1 - 0.2 * fall, -0.95)
	return Vector3(u * ARCH_W, -0.135 - 0.175 * fall, -0.63 - 0.05 * u * u)


## The reflector gunsight on the coaming: a brass drum and the tilted glass
## over it (hud_quad: the overlay draws the sight's ring there).
func _gunsight() -> void:
	var y0 := -0.11
	var z0 := -0.74
	var r := 0.032
	for k in 10:
		var a0 := TAU * k / 10.0
		var a1 := TAU * (k + 1) / 10.0
		var c0 := Vector3(cos(a0) * r, y0, z0 + sin(a0) * r)
		var c1 := Vector3(cos(a1) * r, y0, z0 + sin(a1) * r)
		quad(c0 + Vector3(0, 0.05, 0), c1 + Vector3(0, 0.05, 0), c1, c0, P["brass"])
		quad(c0 + Vector3(0, 0.05, 0), Vector3(0, y0 + 0.05, z0), Vector3(0, y0 + 0.05, z0), c1 + Vector3(0, 0.05, 0), P["brass"], true, Color(0.8, 0.8, 0.8))
	var hw := 0.07
	var gb := y0 + 0.055
	var gt := gb + 0.11
	for sx in [-1.0, 1.0]:
		bar(Vector3(sx * (hw + 0.005), gb - 0.006, z0 - 0.005), Vector3(sx * (hw + 0.005), gt + 0.004, z0 - 0.03), 0.007, 0.007, Vector3(0, 0, 1), P["brass"])
	bar(Vector3(-hw - 0.006, gb - 0.006, z0 - 0.005), Vector3(hw + 0.006, gb - 0.006, z0 - 0.005), 0.008, 0.008, Vector3(0, 1, 0), P["brass"])
	hud_quad = PackedVector3Array([Vector3(-hw, gt, z0 - 0.03), Vector3(hw, gt, z0 - 0.03), Vector3(hw, gb, z0 - 0.005), Vector3(-hw, gb, z0 - 0.005)])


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
		bar(p0, p1, 0.03, t, inward, reg, Color.WHITE, true, Rect2(float(k % 3) / 3.0, 0, 1.0 / 3.0, 1))


## The cowling seen over the coaming: a red hood from behind the
## windscreen to the engine, its back nearly level with the eye, dropping
## towards the nose; a navy ring at the front.
func _cowling() -> void:
	var rings := [[-0.9, 0.48, -0.1], [-1.5, 0.52, -0.065], [-2.3, 0.5, -0.08], [-3.0, 0.45, -0.14], [-3.2, 0.42, -0.17]]
	var n := 12
	for j in rings.size() - 1:
		var a: Array = rings[j]
		var b: Array = rings[j + 1]
		var reg: Rect2 = P["coaming"] if j == rings.size() - 2 else P["cowl"]
		for k in n:
			var t0 := PI * k / n
			var t1 := PI * (k + 1) / n
			var p := func(rr: Array, t: float) -> Vector3:
				return Vector3(-cos(t) * float(rr[1]), float(rr[2]) - float(rr[1]) * 0.7 * (1.0 - sin(t)), float(rr[0]))
			quad(p.call(a, t0), p.call(a, t1), p.call(b, t1), p.call(b, t0), reg, true, Color.WHITE, Rect2(float(k) / n, 0, 1.0 / n, 1))


# ------------------------------------------------------------------ per frame

func update(delta: float, alpha: float) -> void:
	var was := active
	active = alpha > 0.01 and game != null and game.jet != null
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED
	canvas_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED # (the painted atlas replaced it)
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
	var amb: Color = dn.amb_color if dn != null else Color.WHITE
	for m: ShaderMaterial in [mat, panel_mat]:
		m.set_shader_parameter("sun_dir", b.inverse() * sw)
		m.set_shader_parameter("sun_k", (1.0 - nt) * 0.85)
		m.set_shader_parameter("amb_col", Vector3(amb.r, amb.g, amb.b) * lerpf(0.75, 0.55, nt))
		m.set_shader_parameter("night", nt)
		m.set_shader_parameter("glow_col", Vector3(glow.r, glow.g, glow.b))
		m.set_shader_parameter("flash", 0.0)
	glass_mat.albedo_color = Color(0.85, 0.95, 0.9, 0.035 + 0.015 * nt)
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
	cam.transform = Transform3D(Basis(Vector3.UP, look.x) * Basis(Vector3.RIGHT, look.y), _head + Basis(Vector3.UP, look.x) * Vector3(0, 0, 0.02))
	cam.fov = gc.fov
	# stick and throttle follow the controls
	var st: Vector2 = jet._stick()
	_stick.basis = Basis(Vector3.RIGHT, -st.y * 0.22) * Basis(Vector3.BACK, -st.x * 0.28)
	_thr.position = Vector3(-0.43, -0.41, lerpf(-0.26, -0.44, jet.throttle))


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
	var fwd := Vector3(0, 0, -1000)
	var bs := Vector2.INF if cam.is_position_behind(fwd) else cam.unproject_position(fwd)
	return [r, bs]


## Screen y of the glareshield lip at the screen centre (helmet symbology
## is hidden below it).
func lip_y() -> float:
	var p := Vector3(0, -0.145, -0.63)
	if cam.is_position_behind(p):
		return 1e9
	return cam.unproject_position(p).y
