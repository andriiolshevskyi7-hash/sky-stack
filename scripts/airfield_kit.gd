class_name AirfieldKit
extends RefCounted
## The airfield's buildings from the artist's model sheet
## (docs/concepts/airfield/airfield_kit_01.png), each a mesh at three levels
## of detail (0 near .. 2 far):
##   hangar_l  - the big arched hangar: corrugated arch on a low wall, a
##               double plank door, a louvre over it, lamps either side,
##               skylights along the ridge, a row of windows down each side;
##   hangar_s  - the small arched hangar, the same build;
##   barracks  - the arched hut: a small door with a step, windows along;
##   hq        - the HQ: a long low block, the control tower in the middle
##               (glazed cab, railing, aerials, the flag), a rear block;
##   garage    - flat roof, two roller doors with a strip of windows,
##               a chimney, lamps;
##   tanks     - two fuel tanks with pipes inside a chain-link fence;
##   revet     - the sandbag revetment for a plane (a horseshoe);
##   aa        - the AA position: a ring of sandbags, a twin gun;
##   mast      - the radio mast (a lattice, red lights on top) on its pad;
##   sock      - the windsock.
## Local frame: x across, y up, z the depth; the front (the door, the
## opening) faces +z. Sizes in world units (our planes' scale: a fighter is
## 40 long, ~43 across), from the airfield plan. No normals: the shader
## lights the faces flat from the screen-space derivatives. COLOR.a holds the
## material (see airfield_kit.gdshader), UV a coordinate for its pattern.

const KINDS := ["hangar_l", "hangar_s", "barracks", "hq", "garage", "tanks", "revet", "aa", "mast", "sock", "truck", "stack"]
## footprint (x, z) and height of each kind
## (the proportions the sheet's: height and depth follow its front and
## side views at the width the plan gives)
const SIZE := {
	"hangar_l": Vector3(96, 51.9, 112), "hangar_s": Vector3(60, 41.3, 74), "barracks": Vector3(40, 33, 78.8),
	"hq": Vector3(124, 20.1, 116.5), "garage": Vector3(66, 23.5, 68.7), "tanks": Vector3(84, 32.4, 70),
	"revet": Vector3(76, 13, 76), "aa": Vector3(40, 8, 40), "mast": Vector3(30, 46, 30), "sock": Vector3(10, 13, 10),
	# our truck (vehicles_kit_01: Valdmark's, olive), at the old 40 m
	# planes' scale (Airfield shrinks it to real size)
	"truck": Vector3(12.7, 15.0, 28.6),
	"stack": Vector3(14, 6, 12),
}
## The sheet's drawings on the walls (tools/airfield_tex.py cuts them to
## assets/airfield/<kind>_f.png, _s.png): for the front and the side view,
## the body's span across the crop in pixels [left, right] (the model's
## -x..+x for the front, +z..-z for the side) and the ground's row; the
## scale is the model's width (depth) over that span. "roof": the front
## view's rows the flat roof shows in, seen from above [at the front edge,
## at the back], laid over the roof's depth; "barrel": the arch sheds,
## their curved shell all in the side view.
const TEX := {
	"hangar_l": {"f": [17, 315, 161], "s": [8, 306, 138], "barrel": true},
	"hangar_s": {"f": [17, 200, 126], "s": [13, 207, 108], "barrel": true},
	"barracks": {"f": [26, 170, 119], "s": [11, 276, 111], "barrel": true},
	"hq": {"f": [4, 312, 200], "s": [15, 264, 193], "roof_tile": true},
	"garage": {"f": [26, 256, 126], "s": [20, 245, 117], "roof_tile": true},
	"tanks": {"f": [3, 296, 138], "s": [2, 235, 133], "roof": [25, 10]},
	"revet": {"bag": true},
	"aa": {"bag": true},
	# side view: [left (the bumper), right, ground row]; top view: [left
	# (the bumper), right, the middle row]
	"truck": {"vehicle": true, "s": [5, 442, 232], "t": [8, 420, 102]},
}
## the props atlas (assets/airfield/props.png, 128 px; tools/airfield_tex.py
## cuts it from props_kit_01 and the airfield sheet): its rects in pixels
const ATLAS := {
	"crate_x": Rect2(0, 0, 36, 28), "crate_p": Rect2(40, 0, 25, 24),
	"barrel": Rect2(0, 40, 112, 75), "sock": Rect2(66, 0, 60, 9),
}
const ATLAS_PX := 128.0
## the materials (COLOR.a)
const PLAIN := 1.0
const RIB := 0.9 # corrugated metal: ribs across UV.x every 2.6
const ROOF := 0.8 # roofs: a little sun sheen on the top faces
const GLASS := 0.6 # windows: dark by day, warm at dusk and night
const LAMP := 0.5 # door lamps: as the windows, brighter
const RED := 0.4 # the mast's warning lights
const PLANK := 0.3 # boards / roller slats: lines across UV.x every 1.6
const FENCE := 0.2 # chain-link: only its wires drawn
const BAG := 0.1 # sandbags: the sheet's bags (UV: along, up + 8 x variant)
const TEXP := 0.06 # the props atlas at UV (crates, barrels), snow on top
const TEXN := 0.03 # the props atlas at UV, no snow (the windsock)
const CRATE := 0.7 # crates: planks, never the sheet's drawing
## the colours (the sheet's)
const METAL := Color(0.56, 0.54, 0.74)
const WALL := Color(0.6, 0.59, 0.68)
const DOOR := Color(0.47, 0.46, 0.6)
const DARK := Color(0.24, 0.24, 0.32)
const WOOD := Color(0.58, 0.42, 0.27)
const BAGC := Color(0.7, 0.6, 0.47)
const FLAG := Color(0.16, 0.28, 0.68)
const WHITE := Color(0.93, 0.94, 0.98)
const REDC := Color(0.86, 0.2, 0.16)
const GUN := Color(0.42, 0.44, 0.34)
const LIT := Color(0.98, 0.76, 0.38)
const STEEL := Color(0.5, 0.5, 0.58)
const MASTC := Color(0.27, 0.28, 0.4) # the sheet's mast: dark slate

static var _cache := {}
static var _mats := {}

var v := PackedVector3Array()
var c := PackedColorArray()
var u := PackedVector2Array()
var lod := 0


static func mesh(kind: String, p_lod: int) -> ArrayMesh:
	var key := "%s:%d" % [kind, p_lod]
	if not _cache.has(key):
		var k := AirfieldKit.new()
		k.lod = p_lod
		k.call("_" + kind)
		_cache[key] = k.commit()
	return _cache[key]


## The kind's material: the sheet's drawings projected on its faces
## (TEX), or none (the plain colours); `shader` the kit's.
static func material(kind: String, shader: Shader) -> ShaderMaterial:
	if _mats.has(kind):
		return _mats[kind]
	var m := ShaderMaterial.new()
	m.shader = shader
	m.set_shader_parameter("tex_p", load("res://assets/airfield/props.png"))
	if TEX.has(kind) and TEX[kind].has("bag"):
		m.set_shader_parameter("mode", 3)
		m.set_shader_parameter("tex_f", load("res://assets/airfield/bag.png"))
	elif TEX.has(kind) and TEX[kind].has("vehicle"):
		var t: Dictionary = TEX[kind]
		var sz: Vector3 = SIZE[kind]
		var ts: Texture2D = load("res://assets/airfield/%s_s.png" % kind)
		var tt: Texture2D = load("res://assets/airfield/%s_t.png" % kind)
		var sd: Array = t["s"]
		var tp: Array = t["t"]
		var ss := sz.z / float(sd[1] - sd[0])
		var st := sz.z / float(tp[1] - tp[0])
		m.set_shader_parameter("mode", 4)
		m.set_shader_parameter("tex_s", ts)
		m.set_shader_parameter("tex_f", tt)
		m.set_shader_parameter("s_map", Vector4(sz.z * 0.5 + sd[0] * ss, sd[2] * ss, ts.get_width() * ss, ts.get_height() * ss))
		# the top view: its left edge (z), its top row's x, its width, height
		m.set_shader_parameter("f_map", Vector4(sz.z * 0.5 + tp[0] * st, -tp[2] * st, tt.get_width() * st, tt.get_height() * st))
	elif TEX.has(kind):
		var t: Dictionary = TEX[kind]
		var sz: Vector3 = SIZE[kind]
		var tf: Texture2D = load("res://assets/airfield/%s_f.png" % kind)
		var ts: Texture2D = load("res://assets/airfield/%s_s.png" % kind)
		var f: Array = t["f"]
		var sd: Array = t["s"]
		var sf := sz.x / float(f[1] - f[0])
		var ss := sz.z / float(sd[1] - sd[0])
		m.set_shader_parameter("tex_f", tf)
		m.set_shader_parameter("tex_s", ts)
		# the image's left edge, its top (model units), its width, height
		m.set_shader_parameter("f_map", Vector4(-sz.x * 0.5 - f[0] * sf, f[2] * sf, tf.get_width() * sf, tf.get_height() * sf))
		m.set_shader_parameter("s_map", Vector4(sz.z * 0.5 + sd[0] * ss, sd[2] * ss, ts.get_width() * ss, ts.get_height() * ss))
		m.set_shader_parameter("mode", 2 if t.get("barrel", false) else 1)
		m.set_shader_parameter("s_clip", Vector2((sd[0] + 9.0) / ts.get_width(), (sd[1] - 9.0) / ts.get_width()))
		if t.has("roof_tile"):
			var rt: Texture2D = load("res://assets/airfield/roof.png")
			m.set_shader_parameter("tex_r", rt)
			m.set_shader_parameter("r_tile", Vector2(sz.x, sz.z))
		if t.get("barrel", false):
			var wall: float = sz.y * (0.3 if kind == "hangar_l" else 0.34)
			m.set_shader_parameter("arch", Vector3(sz.x * 0.5, wall, sz.y))
		if t.has("roof"):
			var r: Array = t["roof"]
			m.set_shader_parameter("roof", Vector4(sz.z * 0.5, -sz.z * 0.5, float(r[0]) / tf.get_height(), float(r[1]) / tf.get_height()))
	_mats[kind] = m
	return m


func commit() -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_TEX_UV] = u
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


func tris() -> int:
	return v.size() / 3


# ------------------------------------------------------------- primitives

func _mc(col: Color, mat: float) -> Color:
	return Color(col.r, col.g, col.b, mat)


func tri(a: Vector3, b: Vector3, d: Vector3, col: Color, mat: float, ua := Vector2.ZERO, ub := Vector2.ZERO, ud := Vector2.ZERO) -> void:
	var cc := _mc(col, mat)
	v.append_array([a, b, d])
	c.append_array([cc, cc, cc])
	u.append_array([ua, ub, ud])


func quad(a: Vector3, b: Vector3, d: Vector3, e: Vector3, col: Color, mat: float, ua := Vector2.ZERO, ub := Vector2.ZERO, ud := Vector2.ZERO, ue := Vector2.ZERO) -> void:
	tri(a, b, d, col, mat, ua, ub, ud)
	tri(a, d, e, col, mat, ua, ud, ue)


## A box: centre of its base, half sizes, yaw; the top its own colour and
## material if given.
func box(base: Vector3, hs: Vector3, col: Color, mat := PLAIN, yaw := 0.0, top := Color(-1, 0, 0), top_mat := -1.0) -> void:
	var b := Basis(Vector3.UP, yaw)
	var o := base + Vector3(0, hs.y, 0)
	var p := func(x: float, y: float, z: float) -> Vector3: return o + b * Vector3(x * hs.x, y * hs.y, z * hs.z)
	var tc := top if top.r >= 0.0 else col
	var tm := top_mat if top_mat >= 0.0 else mat
	quad(p.call(-1, 1, -1), p.call(1, 1, -1), p.call(1, 1, 1), p.call(-1, 1, 1), tc, tm,
		Vector2(-hs.x, -hs.z), Vector2(hs.x, -hs.z), Vector2(hs.x, hs.z), Vector2(-hs.x, hs.z))
	# sides: UV.x along the face, UV.y up
	var sides := [[Vector2(-1, 1), Vector2(1, 1), hs.x], [Vector2(1, 1), Vector2(1, -1), hs.z],
		[Vector2(1, -1), Vector2(-1, -1), hs.x], [Vector2(-1, -1), Vector2(-1, 1), hs.z]]
	for s: Array in sides:
		var a2: Vector2 = s[0]
		var b2: Vector2 = s[1]
		var w: float = s[2]
		quad(p.call(a2.x, -1, a2.y), p.call(b2.x, -1, b2.y), p.call(b2.x, 1, b2.y), p.call(a2.x, 1, a2.y), col, mat,
			Vector2(-w, 0), Vector2(w, 0), Vector2(w, hs.y * 2.0), Vector2(-w, hs.y * 2.0))


## A beam between two points (square section 2r).
func beam(a: Vector3, b: Vector3, r: float, col: Color, mat := PLAIN) -> void:
	var d := b - a
	var y := d.normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized() * r
	var z := x.cross(y).normalized() * r
	var cs := [x + z, x - z, -x - z, -x + z]
	for i in 4:
		var p0: Vector3 = cs[i]
		var p1: Vector3 = cs[(i + 1) % 4]
		quad(a + p0, a + p1, b + p1, b + p0, col, mat)


## An upright cylinder: base centre, radius, height, segments; the top a
## flat cap or a low dome (dome > 0: its rise). UV.x round it, UV.y up.
func cyl(base: Vector3, r: float, h: float, seg: int, col: Color, mat := PLAIN, top := Color(-1, 0, 0), top_mat := -1.0, dome := 0.0) -> void:
	var tc := top if top.r >= 0.0 else col
	var tm := top_mat if top_mat >= 0.0 else mat
	var apex := base + Vector3(0, h + dome, 0)
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var p0 := base + Vector3(cos(a0) * r, 0, sin(a0) * r)
		var p1 := base + Vector3(cos(a1) * r, 0, sin(a1) * r)
		var l0 := r * a0
		var l1 := r * a1
		quad(p0, p1, p1 + Vector3(0, h, 0), p0 + Vector3(0, h, 0), col, mat, Vector2(l0, 0), Vector2(l1, 0), Vector2(l1, h), Vector2(l0, h))
		tri(p0 + Vector3(0, h, 0), p1 + Vector3(0, h, 0), apex, tc, tm, Vector2(p0.x, p0.z), Vector2(p1.x, p1.z), Vector2(apex.x, apex.z))


## A flat panel facing +z (or turned by yaw) a hair off a wall: windows,
## doors, lamps. Centre, half width, half height.
func panel(cen: Vector3, hw: float, hh: float, col: Color, mat: float, yaw := 0.0, off := 0.12) -> void:
	var b := Basis(Vector3.UP, yaw)
	var o := cen + b * Vector3(0, 0, off)
	var x := b * Vector3(hw, 0, 0)
	var y := Vector3(0, hh, 0)
	quad(o - x - y, o + x - y, o + x + y, o - x + y, col, mat, Vector2(-hw, -hh), Vector2(hw, -hh), Vector2(hw, hh), Vector2(-hw, hh))


## A box with the props atlas's rect `r` on its sides and `rt` on top.
func abox(base: Vector3, hs: Vector3, yaw: float, r: Rect2, rt: Rect2) -> void:
	var b := Basis(Vector3.UP, yaw)
	var o := base + Vector3(0, hs.y, 0)
	var p := func(x: float, y: float, z: float) -> Vector3: return o + b * Vector3(x * hs.x, y * hs.y, z * hs.z)
	var uv := func(rc: Rect2, x: float, y: float) -> Vector2: return (rc.position + rc.size * Vector2(x, y)) / ATLAS_PX
	quad(p.call(-1, 1, -1), p.call(1, 1, -1), p.call(1, 1, 1), p.call(-1, 1, 1), WOOD, TEXP,
		uv.call(rt, 0, 0), uv.call(rt, 1, 0), uv.call(rt, 1, 1), uv.call(rt, 0, 1))
	for s: Array in [[Vector2(-1, 1), Vector2(1, 1)], [Vector2(1, 1), Vector2(1, -1)], [Vector2(1, -1), Vector2(-1, -1)], [Vector2(-1, -1), Vector2(-1, 1)]]:
		var a2: Vector2 = s[0]
		var b2: Vector2 = s[1]
		quad(p.call(a2.x, -1, a2.y), p.call(b2.x, -1, b2.y), p.call(b2.x, 1, b2.y), p.call(a2.x, 1, a2.y), WOOD, TEXP,
			uv.call(r, 0, 1), uv.call(r, 1, 1), uv.call(r, 1, 0), uv.call(r, 0, 0))


## A barrel (props atlas: staves and hoops round it, mirrored at the back),
## its lid plain, snow on it.
func barrel(base: Vector3, r: float, h: float, seg: int) -> void:
	var rc: Rect2 = ATLAS["barrel"]
	var lid := Color(0.36, 0.3, 0.26)
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var p0 := base + Vector3(cos(a0) * r, 0, sin(a0) * r)
		var p1 := base + Vector3(cos(a1) * r, 0, sin(a1) * r)
		var u0 := (rc.position.x + rc.size.x * absf(1.0 - 2.0 * float(i) / seg)) / ATLAS_PX
		var u1 := (rc.position.x + rc.size.x * absf(1.0 - 2.0 * float(i + 1) / seg)) / ATLAS_PX
		var vt := rc.position.y / ATLAS_PX
		var vb := rc.end.y / ATLAS_PX
		quad(p0, p1, p1 + Vector3(0, h, 0), p0 + Vector3(0, h, 0), WOOD, TEXN, Vector2(u0, vb), Vector2(u1, vb), Vector2(u1, vt), Vector2(u0, vt))
		tri(p0 + Vector3(0, h, 0), p1 + Vector3(0, h, 0), base + Vector3(0, h, 0), lid, ROOF)


## A ball: centre, radius, segments round (half as many from pole to pole).
func sphere(cen: Vector3, r: float, seg: int, col: Color, mat: float) -> void:
	var rings := maxi(seg / 2, 2)
	for j in rings:
		var t0 := PI * float(j) / rings - PI * 0.5
		var t1 := PI * float(j + 1) / rings - PI * 0.5
		for i in seg:
			var a0 := TAU * i / seg
			var a1 := TAU * (i + 1) / seg
			var q := func(t: float, a: float) -> Vector3: return cen + Vector3(cos(t) * cos(a), sin(t), cos(t) * sin(a)) * r
			quad(q.call(t0, a0), q.call(t0, a1), q.call(t1, a1), q.call(t1, a0), col, mat)


## Crates (props_kit_01's: the one with the cross, the plank box), one on
## another at the first.
func crates(at: Vector3, n: int, yaw := 0.0) -> void:
	if lod > 0:
		return
	var b := Basis(Vector3.UP, yaw)
	for i in n:
		var s := 1.6 + 0.5 * float(i % 2)
		var p := at + b * Vector3(float(i % 2) * 3.4 - 1.7, 0, float(i / 2) * 3.4)
		var r: Rect2 = ATLAS["crate_x"] if i % 2 == 0 else ATLAS["crate_p"]
		abox(p, Vector3(s, s, s), yaw + 0.1 * i, r, ATLAS["crate_p"])
		if i == 0:
			abox(p + Vector3(0, s * 2.0, 0), Vector3(s * 0.8, s * 0.8, s * 0.8), yaw + 0.3, ATLAS["crate_p"], ATLAS["crate_p"])


# ------------------------------------------------------------ arch sheds

## An arched shed (hangars, the barracks): the arch (a half ellipse) on a
## low wall, W across, H high, D deep, centred on the origin, its front
## (+z) the door's.
func _arch(W: float, H: float, D: float, wall: float, small_door: bool) -> void:
	var n: int = [16, 8, 4][lod]
	var prof: Array[Vector2] = [Vector2(W * 0.5, 0.0)]
	for i in n + 1:
		var a := PI * float(i) / n
		prof.append(Vector2(cos(a) * W * 0.5, wall + (H - wall) * sin(a)))
	prof.append(Vector2(-W * 0.5, 0.0))
	var zf := D * 0.5
	var zb := -D * 0.5
	# the shell and the ends: the sheet's side and front views painted on
	# them (the doors, the louvre, the lamps, the windows, the vents)
	for i in prof.size() - 1:
		var a: Vector2 = prof[i]
		var b: Vector2 = prof[i + 1]
		quad(Vector3(a.x, a.y, zf), Vector3(b.x, b.y, zf), Vector3(b.x, b.y, zb), Vector3(a.x, a.y, zb), METAL, RIB,
			Vector2(zf, a.y), Vector2(zf, b.y), Vector2(zb, b.y), Vector2(zb, a.y))
	for z: float in [zf, zb]:
		for i in range(1, prof.size() - 2):
			var a: Vector2 = prof[i]
			var b: Vector2 = prof[i + 1]
			tri(Vector3(0, 0, z), Vector3(a.x, a.y, z), Vector3(b.x, b.y, z), DOOR.lightened(0.08), PLANK)
		tri(Vector3(0, 0, z), Vector3(W * 0.5, 0, z), Vector3(W * 0.5, wall, z), DOOR.lightened(0.08), PLANK)
		tri(Vector3(0, 0, z), Vector3(-W * 0.5, wall, z), Vector3(-W * 0.5, 0, z), DOOR.lightened(0.08), PLANK)
	if small_door and lod < 2:
		box(Vector3(0, 0, zf + 1.2), Vector3(W * 0.1, 0.35, 1.2), WALL)
	crates(Vector3(-W * 0.5 - 2.5, 0, zf - 3.0), 3)
	crates(Vector3(W * 0.5 + 2.5, 0, zf - 3.0), 2)


func _hangar_l() -> void:
	var s: Vector3 = SIZE["hangar_l"]
	_arch(s.x, s.y, s.z, s.y * 0.3, false)


func _hangar_s() -> void:
	var s: Vector3 = SIZE["hangar_s"]
	_arch(s.x, s.y, s.z, s.y * 0.34, false)


func _barracks() -> void:
	var s: Vector3 = SIZE["barracks"]
	_arch(s.x, s.y, s.z, s.y * 0.34, true)


# --------------------------------------------------------------------- HQ

func _hq() -> void:
	# (measured on the sheet's front and side views: the front's pixel
	# 0.4026, the side's 0.468 world units; the front faces +z)
	var hw := 62.0
	var eave: float = SIZE["hq"].y
	var zf: float = SIZE["hq"].z * 0.5
	# the long one-storey block, its flat roof a hair over the walls
	box(Vector3.ZERO, Vector3(hw, eave * 0.5, zf), WALL, PLAIN, 0.0, WALL, ROOF)
	# the porch under the tower, its steps
	box(Vector3(0, 0, zf + 2.5), Vector3(14.5, 11.25, 2.5), WALL)
	box(Vector3(0, 0, zf + 6.0), Vector3(9.0, 1.0, 1.2), WALL.darkened(0.06))
	# the tower: its shaft, the balcony slab, the glazed cab, the cab's roof
	var tz := 20.9
	box(Vector3(0, 0, tz), Vector3(13.7, 18.1, 15.4), WALL.lightened(0.03), PLAIN, 0.0, WALL, ROOF)
	box(Vector3(0, 36.2, tz), Vector3(15.3, 2.05, 19.0), WALL.darkened(0.06), PLAIN, 0.0, WALL, ROOF)
	box(Vector3(0, 40.3, tz), Vector3(14.0, 4.85, 14.0), DARK, PLAIN, 0.0, WALL, ROOF)
	box(Vector3(0, 50.0, tz), Vector3(15.3, 2.0, 16.5), WALL.darkened(0.04), PLAIN, 0.0, WHITE, ROOF)
	# the vents on the roof
	for p: Vector3 in [Vector3(-43, eave, -18.5), Vector3(41.5, eave, -45.5)]:
		box(p, Vector3(4.5, 6.5, 5.0), WALL.darkened(0.06), PLAIN, 0.0, WALL, ROOF)
	if lod == 2:
		return
	# the cab's railing, the aerials with their red lights
	if lod == 0:
		var r := 15.0
		for k in 4:
			var b := Basis(Vector3.UP, PI * 0.5 * k)
			var a := Vector3(0, 54.0, tz) + b * Vector3(-r, 0, r)
			var e := Vector3(0, 54.0, tz) + b * Vector3(r, 0, r)
			beam(a + Vector3(0, 3.0, 0), e + Vector3(0, 3.0, 0), 0.2, STEEL)
			for i in 5:
				var p := a.lerp(e, float(i) / 4.0)
				beam(p, p + Vector3(0, 3.0, 0), 0.2, STEEL)
		crates(Vector3(-hw - 3.0, 0, zf - 6.0), 3)
	for p: Vector3 in [Vector3(-11.7, 54, tz), Vector3(-2.0, 54, tz), Vector3(9.3, 54, tz)]:
		beam(p, p + Vector3(0, 8.0, 0), 0.3, STEEL)
		panel(p + Vector3(0, 8.4, 0), 0.6, 0.6, REDC, RED, 0.0, 0.0)
	# the flagpole and the flag (the sheet's own flag painted on it)
	var fp := Vector3(0.8, 54.0, tz)
	beam(fp, Vector3(0.8, 79.7, tz), 0.4, STEEL)
	for side: float in [-1.0, 1.0]:
		var o := Vector3(0, 0, 0.06 * side)
		quad(Vector3(2.0, 78.5, tz) + o, Vector3(23.0, 78.5, tz) + o, Vector3(23.0, 65.6, tz) + o, Vector3(2.0, 65.6, tz) + o, FLAG, PLAIN)


# ----------------------------------------------------------------- garage

func _garage() -> void:
	var s: Vector3 = SIZE["garage"]
	var hx := s.x * 0.5
	var hz := s.z * 0.5
	box(Vector3.ZERO, Vector3(hx, s.y * 0.5, hz), WALL, PLAIN, 0.0, WALL, ROOF)
	# the roof slab, overhanging
	box(Vector3(0, s.y, 0), Vector3(hx + 1.7, 0.9, hz + 1.7), WALL.darkened(0.08), PLAIN, 0.0, WHITE, ROOF)
	# the chimney
	cyl(Vector3(-16.6, s.y + 1.8, -hz * 0.4), 1.6, 10.0, [8, 6, 4][lod], STEEL.darkened(0.2))
	crates(Vector3(-hx - 2.6, 0, hz - 3.0), 2)
	crates(Vector3(hx + 2.6, 0, hz - 3.0), 2)


# ------------------------------------------------------------------ tanks

func _tanks() -> void:
	var seg: int = [20, 12, 6][lod]
	for p: Vector3 in [Vector3(-17.4, 0, 6), Vector3(18.2, 0, -6)]:
		cyl(p, 16.0, 29.5, seg, METAL.lightened(0.04), RIB, METAL, ROOF, 3.0)
	if lod == 2:
		return
	# the pipes: along the ground between them and out to the front
	beam(Vector3(-17, 4.0, 23.5), Vector3(18, 4.0, 23.5), 1.1, STEEL)
	beam(Vector3(-4, 14.0, 4), Vector3(4, 14.0, -4), 1.1, STEEL)
	beam(Vector3(-17.4, 4.0, 22.0), Vector3(-17.4, 4.0, 23.5), 1.1, STEEL)
	beam(Vector3(18.2, 4.0, 10), Vector3(18.2, 4.0, 23.5), 1.1, STEEL)
	beam(Vector3(0, 0, 23.5), Vector3(0, 18.0, 23.5), 1.1, STEEL)
	# the fence: posts, a top rail, the chain-link between
	var hx := 42.0
	var hz := 35.0
	var fh := 12.0
	var corners := [Vector3(-hx, 0, -hz), Vector3(hx, 0, -hz), Vector3(hx, 0, hz), Vector3(-hx, 0, hz)]
	for i in 4:
		var a: Vector3 = corners[i]
		var b: Vector3 = corners[(i + 1) % 4]
		var n := int(a.distance_to(b) / 10.0)
		for k in n + 1:
			var p := a.lerp(b, float(k) / n)
			beam(p, p + Vector3(0, fh + 1.0, 0), 0.5, STEEL)
		var ln := a.distance_to(b)
		quad(a, b, b + Vector3(0, fh, 0), a + Vector3(0, fh, 0), STEEL, FENCE, Vector2(0, 0), Vector2(ln, 0), Vector2(ln, fh), Vector2(0, fh))
		if lod == 0:
			beam(a + Vector3(0, fh, 0), b + Vector3(0, fh, 0), 0.3, STEEL)
	box(Vector3(-33, 0, 30), Vector3(3.0, 3.0, 2.0), WOOD, CRATE)
	crates(Vector3(33, 0, 28), 2)


# --------------------------------------------------------------- sandbags

## A ring of sandbags round the origin from angle a0 to a1 (radians, 0 =
## +x, the opening between): `rows` courses, each bag ~5 long.
func _bags(r: float, a0: float, a1: float, rows: int, thick: float, bh := 1.7, blen := 7.0) -> void:
	var bl: float = blen * [1.0, 1.5, 2.6][lod]
	var n := maxi(int(r * (a1 - a0) / bl), 2)
	if lod == 2:
		bh *= float(rows) / maxf(rows - 1, 1)
		rows = maxi(rows - 1, 1)
	for row in rows:
		var off := 0.5 * float(row % 2)
		var rr := r - row * 0.35
		var cnt := n
		for i in cnt:
			var t0 := a0 + (a1 - a0) * (float(i) + off * float(i + 1 < cnt)) / n
			var t1 := a0 + (a1 - a0) * minf(float(i) + 1.0 + off, n) / n
			if t1 <= t0:
				continue
			var m := (t0 + t1) * 0.5
			# (each its own: a gap between, its size and tone a little
			# its own, one of the sheet's six bags)
			var hs := absf(sin(float(i) * 12.9898 + float(row) * 78.233 + r) * 43758.5453)
			hs -= floorf(hs)
			var hl := rr * (t1 - t0) * 0.5 - 0.45 - 0.3 * hs
			var p := Vector3(cos(m) * rr, row * bh * 0.94, sin(m) * rr)
			_bag(p, hl, bh * (0.94 + 0.1 * hs), thick * 0.5 - row * 0.3, m, int(hs * 6.0) % 6, 0.92 + 0.14 * hs)


func _bag(p: Vector3, half_len: float, h: float, half_th: float, ang: float, variant := 0, tone := 1.0) -> void:
	# the bag's long side along the ring's tangent at `ang`
	var t := Vector3(cos(ang), 0, sin(ang)) # radial
	var g := Vector3(-sin(ang), 0, cos(ang)) # tangent
	var lo := p
	var hi := p + Vector3(0, h, 0)
	# (a pillow: its top drawn in)
	var ins := minf(minf(h * 0.3, half_th * 0.35), half_len * 0.3) if lod == 0 else 0.0
	var bc := BAGC * tone
	bc.a = 1.0
	var vy := 8.0 * variant
	var hn := 0.5 # (UV.x: -0.5..0.5 along the bag)
	var pts := func(y: Vector3, a: float, r: float) -> Vector3: return y + g * a + t * r
	# sides (radial in/out, ends)
	quad(pts.call(lo, -half_len, half_th), pts.call(lo, half_len, half_th), pts.call(hi, half_len - ins, half_th - ins), pts.call(hi, -half_len + ins, half_th - ins), bc, BAG, Vector2(-hn, vy), Vector2(hn, vy), Vector2(hn, vy + 1.0), Vector2(-hn, vy + 1.0))
	quad(pts.call(lo, half_len, -half_th), pts.call(lo, -half_len, -half_th), pts.call(hi, -half_len + ins, -half_th + ins), pts.call(hi, half_len - ins, -half_th + ins), bc, BAG, Vector2(-hn, vy), Vector2(hn, vy), Vector2(hn, vy + 1.0), Vector2(-hn, vy + 1.0))
	quad(pts.call(lo, half_len, half_th), pts.call(lo, half_len, -half_th), pts.call(hi, half_len - ins, -half_th + ins), pts.call(hi, half_len - ins, half_th - ins), bc.darkened(0.08), BAG, Vector2(0.42, vy), Vector2(0.49, vy), Vector2(0.49, vy + 1.0), Vector2(0.42, vy + 1.0))
	quad(pts.call(lo, -half_len, -half_th), pts.call(lo, -half_len, half_th), pts.call(hi, -half_len + ins, half_th - ins), pts.call(hi, -half_len + ins, -half_th + ins), bc.darkened(0.08), BAG, Vector2(-0.49, vy), Vector2(-0.42, vy), Vector2(-0.42, vy + 1.0), Vector2(-0.49, vy + 1.0))
	# the top (snow may lie on it)
	quad(pts.call(hi, -half_len + ins, half_th - ins), pts.call(hi, half_len - ins, half_th - ins), pts.call(hi, half_len - ins, -half_th + ins), pts.call(hi, -half_len + ins, -half_th + ins), bc.lightened(0.04), BAG, Vector2(-hn, vy + 0.25), Vector2(hn, vy + 0.25), Vector2(hn, vy + 0.6), Vector2(-hn, vy + 0.6))


func _revet() -> void:
	# a horseshoe open to +z: ~250 degrees of bags round a fighter's place
	# (smaller bags than they were: four courses of ~6, as the sheet's)
	_bags(33.0, PI * 0.5 + 0.95, PI * 2.5 - 0.95, 4, 7.5, 3.3, 6.0)


func _aa() -> void:
	# (two low courses, as the sheet's: the gun stands over them)
	_bags(15.0, PI * 0.5 + 0.35, PI * 2.5 - 0.35, 2, 5.0, 2.7, 5.0)
	# the gun (the sheet's: as tall again as the bags): a pedestal, the
	# mount, two barrels raised
	cyl(Vector3.ZERO, 3.6, 2.4, int([10, 8, 5][lod]), DARK)
	box(Vector3(0, 2.4, 0), Vector3(3.8, 2.4, 3.2), GUN, PLAIN, 0.4, GUN.lightened(0.05))
	if lod < 2:
		box(Vector3(0, 2.4, 0), Vector3(5.0, 0.45, 5.0), GUN.darkened(0.1), PLAIN, 0.4)
	var b := Basis(Vector3.UP, 0.4) * Basis(Vector3.RIGHT, deg_to_rad(70.0))
	# (the sheet's: thin, a little longer than the mount is tall)
	for sx: float in [-1.1, 1.1]:
		var a := Vector3(0, 6.0, 0) + Basis(Vector3.UP, 0.4) * Vector3(sx, 0, 0)
		beam(a, a + b * Vector3(0, 0, -9.0), 0.26, GUN.darkened(0.25))
	if lod == 0:
		crates(Vector3(-6, 0, -9), 2, 0.4)


# ------------------------------------------------------------------ truck

## Our truck: its parts' boxes where the sheet's side and top views draw
## them (front +z; the side view's pixel 0.0654, ground row 232).
func _truck() -> void:
	var olive := Color(0.42, 0.43, 0.27)
	var canvas := Color(0.72, 0.64, 0.5)
	var k := 0.0654
	var zf: float = SIZE["truck"].z * 0.5
	var pz := func(px: float) -> float: return zf - (px - 5.0) * k
	var py := func(row: float) -> float: return (232.0 - row) * k
	var part := func(x0: float, x1: float, r0: float, r1: float, hw: float, col: Color) -> void:
		var za: float = pz.call(x0)
		var zb: float = pz.call(x1)
		var y0: float = py.call(r1)
		var y1: float = py.call(r0)
		box(Vector3(0, y0, (za + zb) * 0.5), Vector3(hw, (y1 - y0) * 0.5, (za - zb) * 0.5), col)
	part.call(15.0, 440.0, 160.0, 195.0, 4.0, olive.darkened(0.3))
	part.call(15.0, 130.0, 85.0, 180.0, 4.8, olive)
	part.call(120.0, 215.0, 35.0, 185.0, 4.2, olive)
	part.call(215.0, 440.0, 3.0, 160.0, 6.3, canvas)
	# the wheels (drawn on the side view): front and rear pairs
	for wx: float in [77.0, 345.0]:
		for sx: float in [-1.0, 1.0]:
			var r := 37.0 * k
			box(Vector3(sx * 5.2, 0, pz.call(wx)), Vector3(1.2, r, r), DARK)


## Crates and fuel drums by a wall (the plan's piles by the buildings).
func _stack() -> void:
	var lod_was := lod
	lod = 0
	crates(Vector3(-3.5, 0, -2.0), 4)
	lod = lod_was
	if lod == 2:
		abox(Vector3(-2, 0, 0), Vector3(5, 2.2, 4), 0.0, ATLAS["crate_x"], ATLAS["crate_p"])
		return
	for p: Vector3 in [Vector3(3.5, 0, -2.5), Vector3(6.2, 0, -1.0), Vector3(4.2, 0, 0.6), Vector3(7.0, 0, 2.2)]:
		barrel(p, 1.25, 3.4, 8 if lod == 0 else 5)


# --------------------------------------------------------------- the mast

func _mast() -> void:
	box(Vector3.ZERO, Vector3(14, 0.4, 14), WALL, PLAIN, 0.0, WALL, ROOF)
	var hgt := 44.0
	var r0 := 5.0
	var r1 := 0.8
	var legs: Array[Vector3] = []
	for k in 4:
		var a := PI * 0.25 + PI * 0.5 * k
		legs.append(Vector3(cos(a), 0, sin(a)))
	var lw: float = [0.35, 0.45, 0.7][lod]
	for k in 4:
		beam(legs[k] * r0 + Vector3(0, 0.8, 0), legs[k] * r1 + Vector3(0, hgt, 0), lw, MASTC)
	var steps: int = [9, 5, 0][lod]
	for i in steps:
		var t0 := float(i) / steps
		var t1 := float(i + 1) / steps
		for k in 4:
			var ra := lerpf(r0, r1, t0)
			var rb := lerpf(r0, r1, t1)
			var a0 := legs[k] * ra + Vector3(0, 0.8 + (hgt - 0.8) * t0, 0)
			var b0 := legs[(k + 1) % 4] * ra + Vector3(0, 0.8 + (hgt - 0.8) * t0, 0)
			var a1 := legs[k] * rb + Vector3(0, 0.8 + (hgt - 0.8) * t1, 0)
			var b1 := legs[(k + 1) % 4] * rb + Vector3(0, 0.8 + (hgt - 0.8) * t1, 0)
			beam(a0, b1, 0.18, MASTC)
			beam(b0, a1, 0.18, MASTC)
			beam(a0, b0, 0.18, MASTC)
	# the red lights: one on top, one under it
	# (balls, as the sheet's, the steel the sheet's dark blue)
	for y: float in [hgt + 3.6, hgt - 0.2]:
		var rr := 1.9 if y > hgt else 1.5
		sphere(Vector3(0, y, 0), rr, [10, 6, 4][lod], REDC, RED)
	beam(Vector3(0, hgt, 0), Vector3(0, hgt + 1.0, 0), 0.3, DARK)
	crates(Vector3(-9, 0.8, 7), 3)
	crates(Vector3(8, 0.8, -9), 2)


func _sock() -> void:
	# the sheet's: a round two-step base, the pole with a ball on top, the
	# sock its red and white bands (the props atlas) round a tapering tube
	cyl(Vector3.ZERO, 1.5, 0.4, [10, 6, 4][lod], WALL, PLAIN, WALL, ROOF)
	cyl(Vector3(0, 0.4, 0), 0.9, 0.5, [8, 6, 4][lod], WALL.darkened(0.05))
	beam(Vector3(0, 0.9, 0), Vector3(0, 12.0, 0), 0.18, STEEL)
	sphere(Vector3(0, 12.15, 0), 0.32, [8, 4, 4][lod], STEEL.lightened(0.15), PLAIN)
	var rc: Rect2 = ATLAS["sock"]
	var seg: int = [8, 6, 4][lod]
	var n: int = [6, 3, 2][lod]
	var ln := 7.6
	for k in n:
		var t0 := float(k) / n
		var t1 := float(k + 1) / n
		var x0 := 0.2 + ln * t0
		var x1 := 0.2 + ln * t1
		var r0 := lerpf(1.25, 0.6, t0)
		var r1 := lerpf(1.25, 0.6, t1)
		var y0 := 11.4 - 0.75 * t0
		var y1 := 11.4 - 0.75 * t1
		var u0 := (rc.position.x + rc.size.x * t0) / ATLAS_PX
		var u1 := (rc.position.x + rc.size.x * t1) / ATLAS_PX
		for i in seg:
			var a0 := TAU * i / seg
			var a1 := TAU * (i + 1) / seg
			# (round it: the strip's rows top to bottom and back)
			var v0 := (rc.position.y + rc.size.y * (0.5 - 0.5 * cos(a0))) / ATLAS_PX
			var v1 := (rc.position.y + rc.size.y * (0.5 - 0.5 * cos(a1))) / ATLAS_PX
			var p0 := Vector3(x0, y0 + cos(a0) * r0, sin(a0) * r0)
			var p1 := Vector3(x0, y0 + cos(a1) * r0, sin(a1) * r0)
			var q0 := Vector3(x1, y1 + cos(a0) * r1, sin(a0) * r1)
			var q1 := Vector3(x1, y1 + cos(a1) * r1, sin(a1) * r1)
			quad(p0, p1, q1, q0, WHITE, TEXN, Vector2(u0, v0), Vector2(u0, v1), Vector2(u1, v1), Vector2(u1, v0))
