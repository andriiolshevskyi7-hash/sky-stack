class_name Airfield
extends Node3D
## Our squadron's airfield. On Valdmark (MAP_SPEC point 1) it is the
## artist's plan (docs/concepts/airfield/airfield_plan.png) at real scale,
## built from the model sheet (AirfieldKit): the runway east-west (1100 m),
## the apron and two big hangars, the HQ with the control tower, two huts,
## hangars, garages, the fuel tanks, the radio mast and the windsock north of
## it, sandbag revetments with fighters, two AA positions, a track round it
## all; packed snow and wheel ruts on the ground (an image, a texel a metre).
## Windows light up at dusk and night (`dark` keeps them off: the blackout
## of mission 12). On the old winter map ([2702, 5200]): a packed-snow
## runway, two hangars, a hut, fuel drums, a windsock. Either way the
## number 7 fighter is parked on its gear (VoxelModel) for the main menu.

const HOME := Vector2(2702.0, 5200.0)
## On Valdmark: MAP_SPEC point 1, our squadron's airfield (62, 84).
const HOME_VALDMARK := Vector2(-32000.0 + 62.0 * 640.0, -32000.0 + 84.0 * 640.0)


static func home_for(m: MountainWorld) -> Vector2:
	return HOME_VALDMARK if m != null and m.valdmark else HOME
const RUNWAY_LEN := 760.0
const RUNWAY_W := 70.0

var built := false
var mw: MountainWorld
## runway centre (on the ground) and direction (unit, horizontal)
var center := Vector3.ZERO
var dir := Vector3.FORWARD
var plane: VoxelModel
var _plane_at := Vector3.ZERO
var _st: SurfaceTool
var _mat: ShaderMaterial

## Valdmark: the site's centre on the grid and in the world (x east, z
## south, units = metres of the map); the plan's px * 0.6, its runway
## stretched to 1100 (tools/gen_valdmark.py AIR_SITE clears and levels it)
const SITE_GRID := Vector2(62.2, 84.0)
const SITE := Vector2(-32000.0 + 62.2 * 640.0, -32000.0 + 84.0 * 640.0)
const RW_HALF := 550.0
const RW_Z := Vector2(67.0, 151.0)
## the buildings: kind, centre (local x, z), yaw (0: the front to the
## south, the runway's side)
const BUILDINGS := [
	["hangar_l", Vector2(-243, -101), 0.0], ["hangar_l", Vector2(-147, -101), 0.0],
	["hq", Vector2(0, -100), 0.0],
	["barracks", Vector2(121, -101), 0.0], ["barracks", Vector2(172, -101), 0.0],
	["hangar_s", Vector2(259, -120), 0.0], ["hangar_s", Vector2(99, -14), 0.0],
	["garage", Vector2(126, -182), 0.0], ["garage", Vector2(340, -120), 0.0],
	["tanks", Vector2(-372, -8), PI * 0.5],
	["revet", Vector2(30, 8), 0.0], ["revet", Vector2(117, 198), PI], ["revet", Vector2(255, 198), PI],
	["aa", Vector2(396, -206), 0.0], ["aa", Vector2(-327, 204), PI],
	["mast", Vector2(-163, -216), 0.0], ["sock", Vector2(-84, -214), 0.0],
	# crates and drums by the walls (the plan's piles)
	["stack", Vector2(-302, -52), 0.2], ["stack", Vector2(-90, -48), -0.3], ["stack", Vector2(-72, -40), 0.1],
	["stack", Vector2(72, -46), 2.9], ["stack", Vector2(146, -54), 0.0], ["stack", Vector2(62, 22), 1.4],
	["stack", Vector2(166, -146), 0.4], ["stack", Vector2(386, -88), -0.6], ["stack", Vector2(-422, -62), 1.0],
	["stack", Vector2(-140, -222), 0.5],
]
## the fighters (centre, yaw: 0 nose north) and the trucks (centre, yaw)
const PLANES := [[Vector2(-232, 4), 0.0, "7"], [Vector2(-152, 4), 0.0, "12"], [Vector2(30, 10), 0.0, "3"],
	[Vector2(117, 200), 0.0, "21"], [Vector2(255, 200), 0.0, "5"]]
const TRUCKS := [[Vector2(-76, -16), PI * 0.5], [Vector2(-357, 58), 0.0], [Vector2(-324, 58), 0.0],
	[Vector2(232, -24), PI * 0.5], [Vector2(325, -84), PI], [Vector2(357, -84), PI]]
## the levels of detail: up to these distances
const LOD_END := [420.0, 1500.0, 9000.0]
## the ground image: a texel a metre over x -700..700, z -320..320
const G_W := 1400
const G_H := 640

## the blackout (mission 12, "Dark airfield"): no window lit
var dark := false
var daynight: DayNight
var kit_mat: ShaderMaterial
## every kind's (the lights set on all)
var kit_mats: Array[ShaderMaterial] = []
var tris := [0, 0, 0]
var planes: Array[VoxelModel] = []


func build(p_mw: MountainWorld) -> void:
	mw = p_mw
	for c in get_children():
		c.queue_free()
	planes.clear()
	if mw.valdmark:
		_build_valdmark()
		built = true
		return
	_find_spot()
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://shaders/airfield.gdshader")
	_st = SurfaceTool.new()
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_runway()
	var side := dir.cross(Vector3.UP).normalized()
	# hangars and the hut along the far side of the apron
	_hangar(center + side * 150.0 - dir * 120.0, 0.0)
	_hangar(center + side * 152.0 + dir * 10.0, 0.0)
	_hut(center + side * 120.0 + dir * 120.0)
	for k in 7:
		_drum(center + side * (96.0 + (k % 3) * 4.0) + dir * (150.0 + (k / 3) * 4.5))
	_windsock(center - side * 70.0 + dir * 180.0)
	var mi := MeshInstance3D.new()
	mi.mesh = _st.commit()
	mi.material_override = _mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	planes.append(_park_plane(center + side * 70.0 - dir * 40.0))
	built = true


## The flattest stretch near home: runway centre and heading.
func _find_spot() -> void:
	var best := INF
	for r in [0.0, 300.0, 600.0, 900.0]:
		for k in (1 if r == 0.0 else 8):
			var a := TAU * k / 8.0
			var c: Vector2 = home_for(mw) + Vector2(cos(a), sin(a)) * r
			for h in 8:
				var ang := PI * h / 8.0
				var d := Vector2(cos(ang), sin(ang))
				var lo := INF
				var hi := -INF
				for i in 9:
					for j in [-1.0, 0.0, 1.0]:
						var p: Vector2 = c + d * (float(i) / 8.0 - 0.5) * RUNWAY_LEN + Vector2(-d.y, d.x) * j * RUNWAY_W * 1.6
						var y := mw.height(p.x, p.y)
						lo = minf(lo, y)
						hi = maxf(hi, y)
				var score: float = hi - lo + r * 0.01
				if score < best:
					best = score
					center = Vector3(c.x, mw.height(c.x, c.y), c.y)
					dir = Vector3(d.x, 0.0, d.y)


func _gy(x: float, z: float) -> float:
	return mw.height(x, z)


# ------------------------------------------------------------------ geometry

func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	# Godot's front faces wind clockwise: the outward normal is (c-a) x (b-a)
	var n := (c - a).cross(b - a).normalized()
	for v in [a, b, c, a, c, d]:
		_st.set_color(col)
		_st.set_normal(n)
		_st.add_vertex(v)


## An oriented box: centre of its base, half sizes (x across, y up, z
## along), yaw basis.
func _box(base: Vector3, hs: Vector3, b: Basis, col: Color, top: Color = Color(-1, 0, 0)) -> void:
	var c := base + b * Vector3(0, hs.y, 0)
	var p := func(x: float, y: float, z: float) -> Vector3: return c + b * Vector3(x * hs.x, y * hs.y, z * hs.z)
	var tc := top if top.r >= 0.0 else col
	_quad(p.call(-1, 1, -1), p.call(-1, 1, 1), p.call(1, 1, 1), p.call(1, 1, -1), tc)
	_quad(p.call(-1, -1, 1), p.call(-1, 1, 1), p.call(-1, 1, -1), p.call(-1, -1, -1), col)
	_quad(p.call(1, -1, -1), p.call(1, 1, -1), p.call(1, 1, 1), p.call(1, -1, 1), col)
	_quad(p.call(-1, -1, -1), p.call(-1, 1, -1), p.call(1, 1, -1), p.call(1, -1, -1), col.darkened(0.06))
	_quad(p.call(1, -1, 1), p.call(1, 1, 1), p.call(-1, 1, 1), p.call(-1, -1, 1), col.darkened(0.06))


## Packed snow strip following the ground, darker wheel tracks, red /
## black marker posts along both edges.
func _runway() -> void:
	var side := dir.cross(Vector3.UP).normalized()
	var n := 30
	var lanes := [-1.0, -0.62, -0.5, -0.12, 0.12, 0.5, 0.62, 1.0]
	var cols := [Color(0.8, 0.84, 0.9), Color(0.66, 0.7, 0.78), Color(0.8, 0.84, 0.9), Color(0.84, 0.87, 0.92), Color(0.8, 0.84, 0.9), Color(0.66, 0.7, 0.78), Color(0.8, 0.84, 0.9)]
	for i in n:
		var t0 := (float(i) / n - 0.5) * RUNWAY_LEN
		var t1 := (float(i + 1) / n - 0.5) * RUNWAY_LEN
		for l in lanes.size() - 1:
			var w0: float = lanes[l] * RUNWAY_W * 0.5
			var w1: float = lanes[l + 1] * RUNWAY_W * 0.5
			var pts: Array[Vector3] = []
			for q in [[t0, w0], [t0, w1], [t1, w1], [t1, w0]]:
				var p: Vector3 = center + dir * float(q[0]) + side * float(q[1])
				p.y = _gy(p.x, p.z) + 0.6
				pts.append(p)
			_quad(pts[0], pts[3], pts[2], pts[1], cols[l])
	var b := Basis.looking_at(dir, Vector3.UP)
	for i in 16:
		var t := (float(i) / 15.0 - 0.5) * RUNWAY_LEN
		for sgn in [-1.0, 1.0]:
			var p: Vector3 = center + dir * t + side * sgn * (RUNWAY_W * 0.5 + 4.0)
			p.y = _gy(p.x, p.z)
			_box(p, Vector3(0.5, 2.2, 0.5), b, Color(0.85, 0.2, 0.14) if i % 2 == 0 else Color(0.12, 0.12, 0.14), Color(0.95, 0.96, 0.98))


## A field hangar: dark green-grey walls, a pitched roof under snow, dark
## open doors facing the runway.
func _hangar(at: Vector3, _yaw: float) -> void:
	at.y = _gy(at.x, at.z)
	var b := Basis.looking_at(-dir.cross(Vector3.UP).normalized(), Vector3.UP)
	var hs := Vector3(34.0, 9.0, 24.0)
	_box(at - Vector3(0, 3, 0), hs + Vector3(0, 1.5, 0), b, Color(0.3, 0.34, 0.33))
	# roof: two slopes, snow on top
	var top := at + Vector3(0, hs.y * 2.0 - 3.0, 0)
	var ridge := top + Vector3(0, 10.0, 0)
	var ax := b.x * (hs.x + 2.0)
	var az := b.z * (hs.z + 2.0)
	var snow := Color(0.93, 0.95, 0.98)
	_quad(top - ax - az, ridge - ax, ridge + ax, top + ax - az, snow)
	_quad(top + ax + az, ridge + ax, ridge - ax, top - ax + az, snow)
	_quad(top - ax - az, top - ax + az, ridge - ax, ridge - ax, Color(0.3, 0.34, 0.33))
	_quad(top + ax + az, top + ax - az, ridge + ax, ridge + ax, Color(0.3, 0.34, 0.33))
	# doors: a dark opening on the runway side
	var door := at + b.z * (-hs.z - 0.2)
	var dx := b.x * hs.x * 0.75
	_quad(door - dx, door - dx + Vector3(0, hs.y * 1.6, 0), door + dx + Vector3(0, hs.y * 1.6, 0), door + dx, Color(0.07, 0.08, 0.09))


func _hut(at: Vector3) -> void:
	at.y = _gy(at.x, at.z)
	var b := Basis.looking_at(dir, Vector3.UP)
	_box(at - Vector3(0, 1, 0), Vector3(9, 5.5, 7), b, Color(0.42, 0.33, 0.24), Color(0.93, 0.95, 0.98))
	_box(at + b * Vector3(0, 0, -7.3), Vector3(2, 3.5, 0.3), b, Color(0.16, 0.12, 0.09))
	_box(at + b * Vector3(5, 9.5, 0), Vector3(0.8, 2.0, 0.8), b, Color(0.25, 0.22, 0.2))


func _drum(at: Vector3) -> void:
	at.y = _gy(at.x, at.z)
	_box(at, Vector3(1.4, 2.0, 1.4), Basis(Vector3.UP, at.x * 0.37), Color(0.28, 0.36, 0.22), Color(0.36, 0.44, 0.3))


func _windsock(at: Vector3) -> void:
	at.y = _gy(at.x, at.z)
	var b := Basis.looking_at(dir, Vector3.UP)
	_box(at, Vector3(0.4, 11.0, 0.4), b, Color(0.55, 0.57, 0.6))
	var sock := at + Vector3(0, 20.0, 0)
	var wb := Basis(Vector3.UP, 0.8)
	for k in 4:
		_box(sock + wb * Vector3(0, -1.0 - k * 0.15, -2.0 - k * 4.0), Vector3(1.6 - k * 0.25, 1.4 - k * 0.2, 2.0), wb, Color(0.95, 0.45, 0.15) if k % 2 == 0 else Color(0.96, 0.96, 0.96))


## The number 7 fighter on its gear: tail down (taildragger), the engine
## idling (prop disc turning), main wheels and tail wheel on the snow.
func _park_plane(at: Vector3, yaw_over := INF, number := "7") -> VoxelModel:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = preload("res://shaders/airfield.gdshader")
	var pl := VoxelModel.new().setup(0, "bf109")
	pl.add_number(number)
	add_child(pl)
	if plane == null:
		plane = pl
	var c: Dictionary = VoxelPlane.CFG["bf109"]
	var wing: Dictionary = c["wing"]
	var wy := float(wing["y"])
	# gear (plane metres): main wheels under the wing roots, tail wheel
	var main_z := float(wing["le0"]) + 0.15
	var wheel_r := 0.33
	var main_y := wy - 1.35
	var tail_z := float(c["tail"]) - 0.45
	var tail_y := -0.05
	var pitch := atan2((tail_y - 0.16) - (main_y - wheel_r), tail_z - main_z)
	var gear := SurfaceTool.new()
	gear.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st0 := _st
	_st = gear
	for sx in [-1.0, 1.0]:
		var top := Vector3(sx * 0.55, wy, main_z + 0.1)
		var wheel := Vector3(sx * 1.0, main_y, main_z)
		_strut(top, wheel, 0.07, Color(0.2, 0.22, 0.25))
		_box(wheel - Vector3(0, wheel_r, 0), Vector3(0.09, wheel_r, wheel_r), Basis.IDENTITY, Color(0.07, 0.07, 0.08))
	_strut(Vector3(0, tail_y + 0.25, tail_z - 0.1), Vector3(0, tail_y, tail_z), 0.04, Color(0.2, 0.22, 0.25))
	_box(Vector3(0, tail_y - 0.16, tail_z), Vector3(0.05, 0.16, 0.16), Basis.IDENTITY, Color(0.07, 0.07, 0.08))
	_st = st0
	var gm := MeshInstance3D.new()
	gm.mesh = gear.commit()
	gm.material_override = _mat
	pl.add_child(gm)
	pl.winter_gear = gm
	# rest on the main wheels' contact point
	var yaw: float = atan2(dir.x, dir.z) + 2.6 if yaw_over == INF else yaw_over
	var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
	var contact := Vector3(0, main_y - wheel_r, main_z) * VoxelPlane.SCALE
	at.y = _gy(at.x, at.z) + 0.6
	var origin := at - b * contact
	pl.position = origin
	pl.basis = b.scaled(Vector3.ONE * VoxelPlane.SCALE)
	if pl == plane:
		_plane_at = origin
	return pl


# Rounded tires and recessed hubs for the summer apron close-up.
func _touring_gear() -> ArrayMesh:
	var old := _st
	_st = SurfaceTool.new()
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [-1, 1]:
		var hub := Vector3(side,-1.73,-1.95)
		_strut(Vector3(side*.55,-.24,-1.84),hub,.075,Color(.25,.28,.30))
		_wheel(hub,.33)
	_strut(Vector3(0,.35,3.8),Vector3(0,-.05,3.95),.05,Color(.25,.28,.30))
	_wheel(Vector3(0,-.05,3.95),.16)
	var mesh := _st.commit()
	_st = old
	return mesh


func _wheel(center: Vector3, radius: float) -> void:
	var profile := [Vector2(-.32,0),Vector2(-.32,.48),Vector2(-.36,.74),
		Vector2(-.22,1),Vector2(.22,1),Vector2(.36,.74),Vector2(.32,.48),Vector2(.32,0)]
	for i in 20:
		var a := Vector3.UP.rotated(Vector3.RIGHT,TAU*i/20.)
		var b := Vector3.UP.rotated(Vector3.RIGHT,TAU*(i+1)/20.)
		for j in 7:
			var u: Vector2 = profile[j]
			var v: Vector2 = profile[j+1]
			var p := center + Vector3.RIGHT*u.x*radius
			var q := center + Vector3.RIGHT*v.x*radius
			var color := Color(.76,.52,.21) if j==0 or j==6 else Color(.07,.08,.11)
			_quad(p+a*u.y*radius,q+a*v.y*radius,q+b*v.y*radius,p+b*u.y*radius,color)


func _strut(a: Vector3, b: Vector3, r: float, col: Color) -> void:
	var d := b - a
	var m := (a + b) * 0.5
	var y := d.normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	var z := x.cross(y)
	_box(m - y * d.length() * 0.5, Vector3(r, d.length() * 0.5, r), Basis(x, y, z), col)


## Where the camera looks (the parked plane, world units).
func parked_at() -> Vector3:
	return _plane_at


# ---------------------------------------------------------------- Valdmark

func _w(l: Vector2) -> Vector3:
	var p := SITE + l
	return Vector3(p.x, mw.height(p.x, p.y), p.y)


func _build_valdmark() -> void:
	center = _w(Vector2(0, (RW_Z.x + RW_Z.y) * 0.5))
	dir = Vector3.RIGHT
	var kit_shader: Shader = preload("res://shaders/airfield_kit.gdshader")
	kit_mat = AirfieldKit.material("mast", kit_shader)
	kit_mats.clear()
	for k: String in AirfieldKit.KINDS:
		kit_mats.append(AirfieldKit.material(k, kit_shader))
	tris = [0, 0, 0]
	for b: Array in BUILDINGS:
		var kind: String = b[0]
		var at := _w(b[1])
		for l in 3:
			var m := AirfieldKit.mesh(kind, l)
			var mi := MeshInstance3D.new()
			mi.mesh = m
			mi.material_override = AirfieldKit.material(kind, kit_shader)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.position = at
			mi.rotation.y = float(b[2])
			mi.visibility_range_begin = 0.0 if l == 0 else float(LOD_END[l - 1])
			mi.visibility_range_end = float(LOD_END[l])
			add_child(mi)
			tris[l] += m.surface_get_array_len(0) / 3
	_ground()
	for p: Array in PLANES:
		# (the model's nose is its -z: yaw PI turns it north... as the plan)
		planes.append(_park_plane(_w(p[0]), float(p[1]), String(p[2])))
	_trucks()


func _trucks() -> void:
	# our olive truck from the vehicles sheet (AirfieldKit "truck")
	var sh: Shader = preload("res://shaders/airfield_kit.gdshader")
	for tr: Array in TRUCKS:
		var at := _w(tr[0])
		for l in 3:
			var mi := MeshInstance3D.new()
			mi.mesh = AirfieldKit.mesh("truck", l)
			mi.material_override = AirfieldKit.material("truck", sh)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.position = at
			mi.rotation.y = float(tr[1])
			mi.visibility_range_begin = 0.0 if l == 0 else float(LOD_END[l - 1])
			mi.visibility_range_end = float(LOD_END[l]) * (0.5 if l == 2 else 1.0)
			add_child(mi)


func _process(_delta: float) -> void:
	# parked planes: no one animates them, so switch their LOD here
	for pl in planes:
		if is_instance_valid(pl) and pl.visible:
			pl.animate(pl.basis.orthonormalized(), 0.0)
	if kit_mat == null:
		return
	var on := 0.0
	if not dark and daynight != null:
		# dusk (the sun low in the afternoon) and night; not at dawn
		var e := daynight.sun_elevation()
		if daynight.night > 0.3 or (e < 0.2 and daynight.t > 0.5):
			on = 1.0
	for km in kit_mats:
		km.set_shader_parameter("lights", on)


# ----------------------------------------------------------------- ground

const PACK := Color(0.34, 0, 0, 1)
const PACK2 := Color(0.4, 0, 0, 1)
const RUT := Color(0.14, 0, 0, 1)
const BANK := Color(0.8, 0, 0, 1)
const ASPH := Color(0.3, 0.5, 0, 1)
const ASPH2 := Color(0.26, 0.5, 0, 1)
const MARK := Color(0.82, 0, 0, 1)
const CONC := Color(0.62, 0.5, 0, 1)
const JOINT := Color(0.52, 0.5, 0, 1)
const YEL := Color(0.5, 1, 0, 1)

var _img: Image
var _rng := RandomNumberGenerator.new()


func _r(x0: float, z0: float, x1: float, z1: float, col: Color) -> void:
	var a := Vector2i(roundi(minf(x0, x1)) + G_W / 2, roundi(minf(z0, z1)) + G_H / 2)
	var b := Vector2i(roundi(maxf(x0, x1)) + G_W / 2, roundi(maxf(z0, z1)) + G_H / 2)
	a = a.clamp(Vector2i.ZERO, Vector2i(G_W, G_H))
	b = b.clamp(Vector2i.ZERO, Vector2i(G_W, G_H))
	if b.x > a.x and b.y > a.y:
		_img.fill_rect(Rect2i(a, b - a), col)


## A ragged patch: the rect, its edges bitten in and out at random.
func _patch(x0: float, z0: float, x1: float, z1: float, col: Color, rag := 6.0) -> void:
	_r(x0, z0, x1, z1, col)
	var per := int((x1 - x0 + z1 - z0) * 2.0 / 7.0)
	for i in per:
		var t := _rng.randf()
		var side := _rng.randi() % 4
		var s := _rng.randf_range(2.0, rag)
		var p: Vector2 = Vector2(lerpf(x0, x1, t), z0 if side == 0 else z1) if side < 2 else Vector2(x0 if side == 2 else x1, lerpf(z0, z1, t))
		_r(p.x - s, p.y - s * 0.6, p.x + s, p.y + s * 0.6, col)


## A track along a polyline: packed snow `w` wide, two dashed ruts.
func _track(pts: Array, w := 10.0, ruts := true) -> void:
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var n := int(a.distance_to(b) / 2.0) + 1
		for k in n + 1:
			var p := a.lerp(b, float(k) / n)
			_r(p.x - w * 0.5, p.y - w * 0.5, p.x + w * 0.5, p.y + w * 0.5, PACK)
	if not ruts:
		return
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var d := (b - a).normalized()
		var side := Vector2(-d.y, d.x)
		var n := int(a.distance_to(b))
		for k in n:
			if k % 6 >= 4:
				continue
			var p := a + d * k
			for o in [-2.6, 2.6]:
				var q: Vector2 = p + side * o
				_r(q.x, q.y, q.x + 1, q.y + 1, RUT)


func _ground() -> void:
	_rng.seed = 2207
	_img = Image.create_empty(G_W, G_H, false, Image.FORMAT_RGBA8)
	_img.fill(Color(0, 0, 0, 0))
	# packed snow round the buildings, the apron's and the garages' yards
	_patch(-330, -240, 390, -36, PACK, 8.0)
	_patch(-410, -60, -330, 40, PACK, 6.0)
	_patch(-200, -250, -60, -195, PACK, 6.0)
	for b: Array in BUILDINGS:
		var c: Vector2 = b[1]
		var sz: Vector3 = AirfieldKit.SIZE[b[0]]
		var hx := sz.x * 0.5 + 10.0
		var hz := sz.z * 0.5 + 10.0
		if b[0] == "revet" or b[0] == "aa":
			hx = sz.x * 0.5 + 6.0
			hz = hx
		_patch(c.x - hx, c.y - hz, c.x + hx, c.y + hz, PACK2 if b[0] != "revet" else PACK, 5.0)
	# the track round the field, its spurs to the AA guns, the mast and out
	# to the valley (north-west)
	var loop := [Vector2(-560, -262), Vector2(560, -262), Vector2(620, -200), Vector2(620, 200), Vector2(560, 262),
		Vector2(-560, 262), Vector2(-620, 200), Vector2(-620, -200), Vector2(-560, -262)]
	_track(loop)
	_track([Vector2(-560, -262), Vector2(-640, -330)])
	_track([Vector2(396, -230), Vector2(470, -262)])
	_track([Vector2(-327, 228), Vector2(-327, 262)])
	_track([Vector2(-163, -235), Vector2(-163, -262)])
	_track([Vector2(-620, 0), Vector2(-410, 0)])
	_track([Vector2(-36, -36), Vector2(400, -36)], 14.0)
	_track([Vector2(126, -205), Vector2(126, -262)])
	_track([Vector2(-84, -222), Vector2(-84, -262)], 6.0)
	_track([Vector2(620, -60), Vector2(380, -60)])
	# the apron: concrete slabs, 8 m, their joints
	_r(-300, -36, -36, 67, CONC)
	for x in range(-300, -36, 8):
		_r(x, -36, x + 1, 67, JOINT)
	for z in range(-36, 67, 8):
		_r(-300, z, -36, z + 1, JOINT)
	# the garage's yard, the small hangar's pad: concrete
	_r(309, -98, 372, -41, CONC)
	_r(70, 26, 128, 40, CONC)
	# the taxiways: asphalt, a yellow line down the middle
	_r(-300, 52, 400, 67, ASPH2)
	_r(-300, 59, 400, 60, YEL)
	for t: Array in [[-162.0, 20.0], [-30.0, -36.0], [24.0, 34.0], [99.0, 38.0], [340.0, -41.0]]:
		var x: float = t[0]
		var z0: float = t[1]
		_r(x - 9, z0, x + 9, 60, ASPH2)
		_r(x - 0.5, z0, x + 0.5, 60, YEL)
	for x: float in [117.0, 255.0]:
		_r(x - 9, 151, x + 9, 166, ASPH2)
		_r(x - 0.5, 151, x + 0.5, 166, YEL)
	# the runway: asphalt, its edge lines, the centre dashes, the
	# threshold stripes at both ends, the numbers' blocks
	_r(-RW_HALF, RW_Z.x, RW_HALF, RW_Z.y, ASPH)
	_r(-RW_HALF, RW_Z.x + 2, RW_HALF, RW_Z.x + 3, MARK)
	_r(-RW_HALF, RW_Z.y - 3, RW_HALF, RW_Z.y - 2, MARK)
	var zc := (RW_Z.x + RW_Z.y) * 0.5
	var x := -RW_HALF + 70.0
	while x < RW_HALF - 70.0:
		_r(x, zc - 1, x + 26, zc + 1, MARK)
		x += 44.0
	for sgn in [-1.0, 1.0]:
		for i in 8:
			var z := RW_Z.x + 8.0 + i * 9.5
			var xa: float = sgn * (RW_HALF - 8.0)
			var xb: float = sgn * (RW_HALF - 42.0)
			_r(xa, z, xb, z + 4.5, MARK)
	# snow banks pushed off the runway and the taxiway, broken where the
	# taxiways come in
	for zz: Array in [[RW_Z.x - 6.0, RW_Z.x - 1.0], [RW_Z.y + 1.0, RW_Z.y + 6.0], [44.0, 51.0]]:
		var on_rw: bool = float(zz[0]) > 60.0
		var xx: float = -RW_HALF - 20.0 if on_rw else -296.0
		var xe: float = RW_HALF + 20.0 if on_rw else 396.0
		while xx < xe:
			var gap := false
			for g: float in [-162.0, -30.0, 24.0, 99.0, 340.0, 117.0, 255.0]:
				if absf(xx - g) < 13.0:
					gap = true
			if not on_rw and xx < -36.0:
				gap = true
			if not gap:
				var h := _rng.randf_range(0.0, 2.5)
				_r(xx, float(zz[0]) + h, xx + _rng.randf_range(3.0, 7.0), float(zz[1]) - _rng.randf_range(0.0, 1.5), BANK)
			xx += _rng.randf_range(3.0, 6.0)
	var tex := ImageTexture.create_from_image(_img)
	var gm := ShaderMaterial.new()
	gm.shader = preload("res://shaders/airfield_ground.gdshader")
	gm.set_shader_parameter("ground", tex)
	var spots := PackedVector2Array()
	for parking in PLANES:
		spots.append(parking[0])
	gm.set_shader_parameter("parking", spots)
	# a grid draped on the ground, 20 m cells
	var nx := G_W / 20
	var nz := G_H / 20
	var vv := PackedVector3Array()
	var uu := PackedVector2Array()
	var o := _w(Vector2.ZERO)
	for j in nz:
		for i in nx:
			var q := [Vector2i(i, j), Vector2i(i + 1, j), Vector2i(i + 1, j + 1), Vector2i(i, j), Vector2i(i + 1, j + 1), Vector2i(i, j + 1)]
			for c: Vector2i in q:
				var l := Vector2(c.x * 20.0 - G_W * 0.5, c.y * 20.0 - G_H * 0.5)
				var p := _w(l)
				vv.append(p - o)
				uu.append(Vector2(float(c.x) / nx, float(c.y) / nz))
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = vv
	a[Mesh.ARRAY_TEX_UV] = uu
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	var mi := MeshInstance3D.new()
	mi.mesh = am
	mi.material_override = gm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = o
	add_child(mi)


# One batch of illustrated trees beyond the perimeter road. Leave both
# runway approaches clear, even where the field meets the valley floor.
var _groves: MultiMeshInstance3D

func show_groves(on: bool) -> void:
	if not is_instance_valid(_groves) and on:
		var gear := _touring_gear()
		for pl in planes:
			pl.summer_gear = MeshInstance3D.new()
			pl.summer_gear.mesh = gear
			pl.summer_gear.material_override = _mat
			pl.summer_gear.visible = false
			pl.add_child(pl.summer_gear)
		for kind in ["hangar_l", "hangar_s"]:
			var mat_index := AirfieldKit.KINDS.find(kind)
			kit_mats[mat_index].set_shader_parameter("facade", load("res://assets/style/swallow.png"))
		var rng := RandomNumberGenerator.new()
		rng.seed = 7341
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.use_custom_data = true
		batch.mesh = QuadMesh.new()
		batch.instance_count = 785
		for i in batch.instance_count:
			var x := rng.randf_range(-950,950)
			var z := rng.randf_range(305,670) * (-1 if i%2 else 1)
			# A deciduous windbreak behind the apron fence.
			if i >= 760:
				x = rng.randf_range(-327,-314)
				z = rng.randf_range(-54,24)
			var tree := _w(Vector2(x,z))
			var tall := rng.randf_range(14,39)
			batch.set_instance_transform(i, Transform3D(Basis.IDENTITY, tree))
			var species := rng.randf() if i < 760 else 0.25
			batch.set_instance_custom_data(i,Color(tall,species,rng.randf(),1))
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://shaders/alpine_grove.gdshader")
		mat.set_shader_parameter("crowns",load("res://assets/style/alpine_trees.png"))
		_groves = MultiMeshInstance3D.new()
		_groves.multimesh = batch
		_groves.material_override = mat
		_groves.extra_cull_margin = 45.0
		_groves.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_groves)
		_meadow()
	if is_instance_valid(_groves):
		_groves.visible = on


## Patches on the apron verge, plus smaller clumps by the hangar posts.
## The two turf beds share their footprint with airfield_ground.
func _meadow() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1904
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.mesh = QuadMesh.new()
	batch.instance_count = 370
	for i in batch.instance_count:
		var x := rng.randf_range(-295,-179)
		var z := rng.randf_range(29,48)
		var h := rng.randf_range(1.4,3.8)
		if i >= 220:
			x = rng.randf_range(-296,-103)
			z = rng.randf_range(-44,-36)
			if minf(absf(x+243),absf(x+147)) < 36:
				h *= 0.28
		elif absf(x+232)<14:
			x += 24.0
		var b := Basis(Vector3.UP,rng.randf_range(-1.45,1.45))
		b = b.scaled_local(Vector3(h*rng.randf_range(2.4,3.6),h,1))
		var at := _w(Vector2(x,z)) + Vector3.UP*0.28
		batch.set_instance_transform(i, Transform3D(b,at))
		batch.set_instance_custom_data(i,Color(rng.randf(),rng.randf(),0))
	var meadow := MultiMeshInstance3D.new()
	meadow.multimesh = batch
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/meadow.gdshader")
	mat.set_shader_parameter("flowers",load("res://assets/style/meadow.png"))
	meadow.material_override = mat
	meadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	meadow.visibility_range_end = 450
	meadow.extra_cull_margin = 6
	_groves.add_child(meadow)
