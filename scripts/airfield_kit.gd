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

const KINDS := ["hangar_l", "hangar_s", "barracks", "hq", "garage", "tanks", "revet", "aa", "mast", "sock"]
## footprint (x, z) and height of each kind
const SIZE := {
	"hangar_l": Vector3(96, 52, 128), "hangar_s": Vector3(60, 32, 78), "barracks": Vector3(40, 21, 84),
	"hq": Vector3(150, 46, 96), "garage": Vector3(66, 15, 44), "tanks": Vector3(84, 26, 64),
	"revet": Vector3(76, 7, 76), "aa": Vector3(40, 9, 40), "mast": Vector3(30, 46, 30), "sock": Vector3(10, 13, 10),
}
## the materials (COLOR.a)
const PLAIN := 1.0
const RIB := 0.9 # corrugated metal: ribs across UV.x every 2.6
const ROOF := 0.8 # a flat roof: under snow but for patches
const GLASS := 0.6 # windows: dark by day, warm at dusk and night
const LAMP := 0.5 # door lamps: as the windows, brighter
const RED := 0.4 # the mast's warning lights
const PLANK := 0.3 # boards / roller slats: lines across UV.x every 1.6
const FENCE := 0.2 # chain-link: only its wires drawn
const BAG := 0.1 # sandbags: seams by UV, snow on top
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

static var _cache := {}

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


func crates(at: Vector3, n: int, yaw := 0.0) -> void:
	if lod > 0:
		return
	var b := Basis(Vector3.UP, yaw)
	for i in n:
		var s := 1.6 + 0.5 * float(i % 2)
		var p := at + b * Vector3(float(i % 2) * 3.4 - 1.7, 0, float(i / 2) * 3.4)
		box(p, Vector3(s, s, s), WOOD, PLANK, yaw + 0.1 * i, WOOD.lightened(0.1), PLANK)
		if i == 0:
			box(p + Vector3(0, s * 2.0, 0), Vector3(s * 0.8, s * 0.8, s * 0.8), WOOD.darkened(0.08), PLANK, yaw + 0.3)


# ------------------------------------------------------------ arch sheds

## An arched shed (hangars, the barracks): the arch (a half ellipse) on a
## low wall, W across, H high, D deep, centred on the origin, its front
## (+z) the door's.
func _arch(W: float, H: float, D: float, wall: float, door_w: float, door_h: float, small_door: bool) -> void:
	var n: int = [16, 8, 4][lod]
	var prof: Array[Vector2] = [Vector2(W * 0.5, 0.0)]
	for i in n + 1:
		var a := PI * float(i) / n
		prof.append(Vector2(cos(a) * W * 0.5, wall + (H - wall) * sin(a)))
	prof.append(Vector2(-W * 0.5, 0.0))
	var zf := D * 0.5
	var zb := -D * 0.5
	# the shell: the low walls plain, the arch corrugated (ribs down the
	# curve, so lines across the length: UV.x the depth)
	for i in prof.size() - 1:
		var a: Vector2 = prof[i]
		var b: Vector2 = prof[i + 1]
		quad(Vector3(a.x, a.y, zf), Vector3(b.x, b.y, zf), Vector3(b.x, b.y, zb), Vector3(a.x, a.y, zb), METAL, RIB,
			Vector2(zf, a.y), Vector2(zf, b.y), Vector2(zb, b.y), Vector2(zb, a.y))
	# the ends: boards (upright: UV.x across), a fan from the floor's middle
	for z: float in [zf, zb]:
		for i in range(1, prof.size() - 2):
			var a: Vector2 = prof[i]
			var b: Vector2 = prof[i + 1]
			tri(Vector3(0, 0, z), Vector3(a.x, a.y, z), Vector3(b.x, b.y, z), DOOR.lightened(0.08), PLANK, Vector2(0, 0), Vector2(a.x, a.y), Vector2(b.x, b.y))
		tri(Vector3(0, 0, z), Vector3(W * 0.5, 0, z), Vector3(W * 0.5, wall, z), DOOR.lightened(0.08), PLANK, Vector2(0, 0), Vector2(W * 0.5, 0), Vector2(W * 0.5, wall))
		tri(Vector3(0, 0, z), Vector3(-W * 0.5, wall, z), Vector3(-W * 0.5, 0, z), DOOR.lightened(0.08), PLANK, Vector2(0, 0), Vector2(-W * 0.5, wall), Vector2(-W * 0.5, 0))
	# the door: two leaves of boards in a dark frame, the seam between
	panel(Vector3(0, door_h * 0.5, zf), door_w * 0.5 + 0.8, door_h * 0.5 + 0.8, DARK, PLAIN, 0.0, 0.08)
	panel(Vector3(0, door_h * 0.5, zf), door_w * 0.5, door_h * 0.5, DOOR, PLANK, 0.0, 0.16)
	if not small_door:
		panel(Vector3(0, door_h * 0.5, zf), 0.35, door_h * 0.5, DARK, PLAIN, 0.0, 0.22)
	if small_door:
		box(Vector3(0, 0, zf + 1.2), Vector3(door_w * 0.6, 0.35, 1.2), WALL)
	# the louvre over the door
	var vy := wall + (H - wall) * 0.82
	panel(Vector3(0, vy, zf), W * 0.04 + 0.6, H * 0.05, DARK, PLANK, 0.0, 0.14)
	if lod == 2:
		return
	# the lamps either side of the door
	for sx: float in [-1.0, 1.0]:
		var lp := Vector3(sx * (door_w * 0.5 + 2.2), door_h * 0.82, zf)
		box(lp + Vector3(0, -0.6, 0.3), Vector3(0.6, 0.6, 0.3), DARK)
		panel(lp, 0.55, 0.55, LIT, LAMP, 0.0, 0.62)
	# windows down both sides, on the low wall
	var nw := maxi(int(D / 15.0), 3)
	for sx: float in [-1.0, 1.0]:
		for i in nw:
			var z := lerpf(zb + D / nw * 0.5, zf - D / nw * 0.5, float(i) / maxf(nw - 1, 1))
			panel(Vector3(sx * W * 0.5, wall * 0.55, z), 1.5, minf(wall * 0.28, 1.4), LIT, GLASS, sx * PI * 0.5, 0.12)
	# skylights along the ridge (the big ones)
	if W > 70.0:
		for i in 3:
			var z := lerpf(zb + D * 0.2, zf - D * 0.2, float(i) / 2.0)
			box(Vector3(0, H - 0.3, z), Vector3(2.2, 0.7, 3.2), DARK, PLAIN, 0.0, DARK, PLAIN)
	crates(Vector3(-W * 0.5 - 2.5, 0, zf - 3.0), 3)
	crates(Vector3(W * 0.5 + 2.5, 0, zf - 3.0), 2)


func _hangar_l() -> void:
	var s: Vector3 = SIZE["hangar_l"]
	_arch(s.x, s.y, s.z, s.y * 0.24, s.x * 0.64, s.y * 0.6, false)


func _hangar_s() -> void:
	var s: Vector3 = SIZE["hangar_s"]
	_arch(s.x, s.y, s.z, s.y * 0.24, s.x * 0.64, s.y * 0.6, false)


func _barracks() -> void:
	var s: Vector3 = SIZE["barracks"]
	_arch(s.x, s.y, s.z, s.y * 0.3, 4.0, 6.5, true)


# --------------------------------------------------------------------- HQ

func _hq() -> void:
	# the front block (one storey), the rear block, the tower between
	var wing_h := 11.0
	box(Vector3(0, 0, 18), Vector3(70, wing_h * 0.5, 14), WALL, PLAIN, 0.0, WALL, ROOF)
	box(Vector3(-12, 0, -18), Vector3(50, wing_h * 0.5 + 1.5, 24), WALL.darkened(0.04), PLAIN, 0.0, WALL, ROOF)
	# parapets
	if lod < 2:
		box(Vector3(0, wing_h, 31.5), Vector3(70, 0.6, 0.5), WALL.darkened(0.08))
		box(Vector3(0, wing_h, 4.5), Vector3(70, 0.6, 0.5), WALL.darkened(0.08))
	# the tower: two storeys more, the glazed cab, its roof, the railing
	var tz := 12.0
	box(Vector3(0, 0, tz), Vector3(11, 15, 11), WALL.lightened(0.03), PLAIN, 0.0, WALL, ROOF)
	box(Vector3(0, 30, tz), Vector3(12.5, 0.6, 12.5), WALL.darkened(0.1), PLAIN, 0.0, WALL, ROOF)
	box(Vector3(0, 31.2, tz), Vector3(10.5, 3.2, 10.5), DARK, PLAIN, 0.0, WALL, ROOF)
	for k in 4:
		var yaw := PI * 0.5 * k
		var b := Basis(Vector3.UP, yaw)
		panel(Vector3(0, 34.4, tz) + b * Vector3(0, 0, 10.5), 9.5, 2.6, LIT, GLASS, yaw, 0.1)
	box(Vector3(0, 37.6, tz), Vector3(12, 0.7, 12), WALL.darkened(0.06), PLAIN, 0.0, WHITE, ROOF)
	# the front door with its step and lamps, under the tower
	panel(Vector3(0, 3.0, 32), 2.4, 3.0, DOOR, PLANK, 0.0, 0.1)
	box(Vector3(0, 0, 33.5), Vector3(5, 0.4, 1.5), WALL.darkened(0.06))
	# windows in rows
	for sx: float in [-1.0, 1.0]:
		for i in 6:
			var x := sx * (16.0 + i * 8.6)
			panel(Vector3(x, 6.0, 32), 2.2, 1.7, LIT, GLASS, 0.0, 0.1)
	for i in 2:
		panel(Vector3(0, 12.0 + i * 8.0, tz + 11), 2.0, 1.8, LIT, GLASS, 0.0, 0.1)
	if lod == 2:
		return
	for i in 7:
		panel(Vector3(-56.0 + i * 13.0, 7.0, -42), 2.0, 1.6, LIT, GLASS, PI, 0.1)
	for sx: float in [-1.0, 1.0]:
		var lp := Vector3(sx * 4.2, 5.6, 32)
		panel(lp, 0.5, 0.5, LIT, LAMP, 0.0, 0.3)
	# the cab's railing, the aerials, the flag
	if lod == 0:
		for k in 4:
			var b := Basis(Vector3.UP, PI * 0.5 * k)
			var a := Vector3(0, 38.3, tz) + b * Vector3(-11.6, 0, 11.6)
			var e := Vector3(0, 38.3, tz) + b * Vector3(11.6, 0, 11.6)
			beam(a + Vector3(0, 1.6, 0), e + Vector3(0, 1.6, 0), 0.15, STEEL)
			for i in 6:
				var p := a.lerp(e, float(i) / 5.0)
				beam(p, p + Vector3(0, 1.6, 0), 0.15, STEEL)
		for p: Vector3 in [Vector3(-8, 38.3, tz - 8), Vector3(8, 38.3, tz - 8), Vector3(8, 38.3, tz + 8)]:
			beam(p, p + Vector3(0, 6, 0), 0.12, STEEL)
			panel(p + Vector3(0, 6.3, 0), 0.4, 0.4, REDC, RED, 0.0, 0.0)
		# boxes on the roofs (vents)
		for p: Vector3 in [Vector3(-48, wing_h, 22), Vector3(46, wing_h, 14), Vector3(-30, wing_h + 3, -26), Vector3(20, wing_h + 3, -30)]:
			box(p, Vector3(3, 1.6, 2.6), WALL.darkened(0.1), PLAIN, 0.0, WALL, ROOF)
		crates(Vector3(-74, 0, 26), 3)
		crates(Vector3(74, 0, 8), 2)
	var fp := Vector3(-9, 38.3, tz + 9)
	beam(fp, fp + Vector3(0, 13, 0), 0.18, STEEL)
	# the flag: blue, a white fir on it (both sides)
	var f0 := fp + Vector3(0.2, 12.6, 0)
	for side: float in [-1.0, 1.0]:
		var o := Vector3(0, 0, 0.05 * side)
		quad(f0 + o, f0 + Vector3(8, 0, 0) + o, f0 + Vector3(8, -5, 0) + o, f0 + Vector3(0, -5, 0) + o, FLAG, PLAIN)
		var o2 := Vector3(0, 0, 0.12 * side)
		var fc := f0 + Vector3(4.0, -0.9, 0) + o2
		for t in 3:
			var y := -0.9 * t
			tri(fc + Vector3(0, y, 0), fc + Vector3(1.0 + 0.4 * t, y - 1.4, 0), fc + Vector3(-1.0 - 0.4 * t, y - 1.4, 0), WHITE, PLAIN)


# ----------------------------------------------------------------- garage

func _garage() -> void:
	var s: Vector3 = SIZE["garage"]
	var hx := s.x * 0.5
	var hz := s.z * 0.5
	box(Vector3.ZERO, Vector3(hx, s.y * 0.5, hz), WALL, PLAIN, 0.0, WALL, ROOF)
	box(Vector3(0, s.y, 0), Vector3(hx + 1.0, 0.5, hz + 1.0), WALL.darkened(0.08), PLAIN, 0.0, WHITE, ROOF)
	for sx: float in [-1.0, 1.0]:
		var dc := Vector3(sx * hx * 0.48, 5.2, hz)
		panel(dc, hx * 0.36 + 0.6, 5.8, DARK.darkened(0.2), PLAIN, 0.0, 0.06)
		panel(dc, hx * 0.36, 5.2, DARK.lightened(0.06), PLANK, 0.0, 0.12)
		panel(dc + Vector3(0, 1.6, 0), hx * 0.3, 0.7, LIT, GLASS, 0.0, 0.2)
		if lod < 2:
			panel(Vector3(sx * (hx - 1.6), 9.6, hz), 0.5, 0.5, LIT, LAMP, 0.0, 0.3)
	if lod < 2:
		for i in 3:
			panel(Vector3(-hx * 0.5 + i * hx * 0.5, 6.5, -hz), 1.6, 1.4, LIT, GLASS, PI, 0.1)
		# (the sheet's side view: three small windows along the wall)
		for sx: float in [-1.0, 1.0]:
			for i in 3:
				panel(Vector3(sx * hx, 6.5, -hz * 0.5 + i * hz * 0.5), 1.6, 1.4, LIT, GLASS, sx * PI * 0.5, 0.1)
		cyl(Vector3(-hx * 0.55, s.y + 1.0, -hz * 0.3), 1.0, 5.0, 6 if lod == 0 else 4, STEEL.darkened(0.2))
		crates(Vector3(-hx - 2.6, 0, hz - 3.0), 2)
		crates(Vector3(hx + 2.6, 0, hz - 3.0), 2)


# ------------------------------------------------------------------ tanks

func _tanks() -> void:
	var seg: int = [16, 10, 6][lod]
	for p: Vector3 in [Vector3(-17, 0, 2), Vector3(17, 0, -4)]:
		cyl(p, 14.0, 21.0, seg, METAL.lightened(0.04), RIB, METAL, ROOF, 3.0)
	if lod == 2:
		return
	# the pipes: along the ground between them and out to the front
	beam(Vector3(-17, 4.0, 16.5), Vector3(17, 4.0, 16.5), 0.9, STEEL)
	beam(Vector3(-4, 4.0, 2), Vector3(4, 4.0, -4), 0.9, STEEL)
	beam(Vector3(-17, 4.0, 15.8), Vector3(-17, 4.0, 16.5), 0.9, STEEL)
	beam(Vector3(17, 4.0, 10), Vector3(17, 4.0, 16.5), 0.9, STEEL)
	beam(Vector3(0, 0, 16.5), Vector3(0, 4.0, 16.5), 0.9, STEEL)
	beam(Vector3(-17, 21.0, 2), Vector3(-17, 25.0, 2), 0.6, STEEL)
	# the fence: posts, a top rail, the chain-link between
	var hx := 41.0
	var hz := 31.0
	var corners := [Vector3(-hx, 0, -hz), Vector3(hx, 0, -hz), Vector3(hx, 0, hz), Vector3(-hx, 0, hz)]
	for i in 4:
		var a: Vector3 = corners[i]
		var b: Vector3 = corners[(i + 1) % 4]
		var gate := i == 2
		var n := int(a.distance_to(b) / 8.0)
		for k in n + 1:
			var p := a.lerp(b, float(k) / n)
			beam(p, p + Vector3(0, 5.0, 0), 0.25, STEEL)
		var ln := a.distance_to(b)
		if gate:
			# (the gate in the front: a gap in its middle)
			var m := a.lerp(b, 0.5)
			var dirv := (b - a).normalized()
			for seg2: Array in [[a, m + dirv * 5.0], [m - dirv * 5.0, b]]:
				var s0: Vector3 = seg2[0]
				var s1: Vector3 = seg2[1]
				quad(s0, s1, s1 + Vector3(0, 5, 0), s0 + Vector3(0, 5, 0), STEEL, FENCE, Vector2(0, 0), Vector2(s0.distance_to(s1), 0), Vector2(s0.distance_to(s1), 5), Vector2(0, 5))
		else:
			quad(a, b, b + Vector3(0, 5, 0), a + Vector3(0, 5, 0), STEEL, FENCE, Vector2(0, 0), Vector2(ln, 0), Vector2(ln, 5), Vector2(0, 5))
		if lod == 0:
			beam(a + Vector3(0, 5, 0), b + Vector3(0, 5, 0), 0.15, STEEL)
	# a box of valves by the gate, crates
	box(Vector3(-30, 0, 22), Vector3(2.4, 2.4, 1.6), DOOR, PLAIN)
	crates(Vector3(33, 0, 20), 2)


# --------------------------------------------------------------- sandbags

## A ring of sandbags round the origin from angle a0 to a1 (radians, 0 =
## +x, the opening between): `rows` courses, each bag ~5 long.
func _bags(r: float, a0: float, a1: float, rows: int, thick: float) -> void:
	var bl := 7.0 if lod < 2 else 14.0
	var n := maxi(int(r * (a1 - a0) / bl), 2)
	var bh := 1.7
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
			var hl := rr * (t1 - t0) * 0.5 - 0.2
			var p := Vector3(cos(m) * rr, row * bh * 0.92, sin(m) * rr)
			_bag(p, hl, bh, thick * 0.5 - row * 0.3, m)


func _bag(p: Vector3, half_len: float, h: float, half_th: float, ang: float) -> void:
	# the bag's long side along the ring's tangent at `ang`
	var t := Vector3(cos(ang), 0, sin(ang)) # radial
	var g := Vector3(-sin(ang), 0, cos(ang)) # tangent
	var lo := p
	var hi := p + Vector3(0, h, 0)
	var ins := 0.35 if lod == 0 else 0.0
	var pts := func(y: Vector3, a: float, r: float) -> Vector3: return y + g * a + t * r
	# sides (radial in/out, ends)
	quad(pts.call(lo, -half_len, half_th), pts.call(lo, half_len, half_th), pts.call(hi, half_len - ins, half_th - ins), pts.call(hi, -half_len + ins, half_th - ins), BAGC, BAG, Vector2(-half_len, 0), Vector2(half_len, 0), Vector2(half_len, h), Vector2(-half_len, h))
	quad(pts.call(lo, half_len, -half_th), pts.call(lo, -half_len, -half_th), pts.call(hi, -half_len + ins, -half_th + ins), pts.call(hi, half_len - ins, -half_th + ins), BAGC, BAG, Vector2(-half_len, 0), Vector2(half_len, 0), Vector2(half_len, h), Vector2(-half_len, h))
	quad(pts.call(lo, half_len, half_th), pts.call(lo, half_len, -half_th), pts.call(hi, half_len - ins, -half_th + ins), pts.call(hi, half_len - ins, half_th - ins), BAGC.darkened(0.08), BAG, Vector2(0, 0), Vector2(0.1, 0), Vector2(0.1, h), Vector2(0, h))
	quad(pts.call(lo, -half_len, -half_th), pts.call(lo, -half_len, half_th), pts.call(hi, -half_len + ins, half_th - ins), pts.call(hi, -half_len + ins, -half_th + ins), BAGC.darkened(0.08), BAG, Vector2(0, 0), Vector2(0.1, 0), Vector2(0.1, h), Vector2(0, h))
	# the top (snow may lie on it)
	quad(pts.call(hi, -half_len + ins, half_th - ins), pts.call(hi, half_len - ins, half_th - ins), pts.call(hi, half_len - ins, -half_th + ins), pts.call(hi, -half_len + ins, -half_th + ins), BAGC.lightened(0.04), BAG, Vector2(0, 2), Vector2(0.1, 2), Vector2(0.1, 2.1), Vector2(0, 2.1))


func _revet() -> void:
	# a horseshoe open to +z: ~250 degrees of bags round a fighter's place
	_bags(33.0, PI * 0.5 + 0.95, PI * 2.5 - 0.95, 4 if lod < 2 else 3, 9.0)


func _aa() -> void:
	_bags(15.0, PI * 0.5 + 0.35, PI * 2.5 - 0.35, 3, 6.0)
	# the gun: a pedestal, the mount, two barrels raised
	cyl(Vector3.ZERO, 2.6, 1.6, int([10, 8, 5][lod]), DARK)
	box(Vector3(0, 1.6, 0), Vector3(2.4, 1.4, 2.0), GUN, PLAIN, 0.4, GUN.lightened(0.05))
	if lod < 2:
		box(Vector3(0, 1.6, 0), Vector3(3.2, 0.3, 3.2), GUN.darkened(0.1), PLAIN, 0.4)
	var b := Basis(Vector3.UP, 0.4) * Basis(Vector3.RIGHT, deg_to_rad(52.0))
	for sx: float in [-0.9, 0.9]:
		var a := Vector3(0, 3.4, 0) + Basis(Vector3.UP, 0.4) * Vector3(sx, 0, 0)
		beam(a, a + b * Vector3(0, 0, -8.5), 0.32, GUN.darkened(0.25))
	if lod == 0:
		crates(Vector3(-6, 0, -9), 2, 0.4)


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
		beam(legs[k] * r0 + Vector3(0, 0.8, 0), legs[k] * r1 + Vector3(0, hgt, 0), lw, DARK)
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
			beam(a0, b1, 0.18, DARK)
			beam(b0, a1, 0.18, DARK)
			beam(a0, b0, 0.18, DARK)
	# the red lights: one on top, one under it
	for y: float in [hgt + 1.3, hgt - 4.0]:
		var rr := 1.2 if y > hgt else 0.9
		box(Vector3(0, y - rr, 0), Vector3(rr, rr, rr), REDC, RED, 0.785)
	beam(Vector3(0, hgt, 0), Vector3(0, hgt + 1.0, 0), 0.3, DARK)
	crates(Vector3(-9, 0.8, 7), 3)
	crates(Vector3(8, 0.8, -9), 2)


func _sock() -> void:
	cyl(Vector3.ZERO, 1.2, 0.6, 6, WALL)
	beam(Vector3(0, 0.6, 0), Vector3(0, 12.0, 0), 0.22, STEEL)
	# the sock: a tapering tube in red and white bands, out along +x
	var seg: int = [8, 6, 4][lod]
	var bands := 4
	for bnd in bands:
		var x0 := 0.6 + bnd * 1.9
		var x1 := x0 + 1.9
		var r0 := 1.25 - bnd * 0.17
		var r1 := r0 - 0.17
		var drop0 := bnd * 0.18
		var drop1 := (bnd + 1) * 0.18
		var col := REDC if bnd % 2 == 0 else WHITE
		for i in seg:
			var a0 := TAU * i / seg
			var a1 := TAU * (i + 1) / seg
			var p0 := Vector3(x0, 11.6 - drop0 + cos(a0) * r0, sin(a0) * r0)
			var p1 := Vector3(x0, 11.6 - drop0 + cos(a1) * r0, sin(a1) * r0)
			var q0 := Vector3(x1, 11.6 - drop1 + cos(a0) * r1, sin(a0) * r1)
			var q1 := Vector3(x1, 11.6 - drop1 + cos(a1) * r1, sin(a1) * r1)
			quad(p0, p1, q1, q0, col, PLAIN)
