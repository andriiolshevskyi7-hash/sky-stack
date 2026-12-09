class_name Airfield
extends Node3D
## Valdmark's snowy front airfield near home ([2702, 5200] on the winter
## map): a packed-snow runway with marker posts, two hangars with snow on
## their roofs, a hut, fuel drums, a windsock, and the number 7 fighter
## parked on its gear (VoxelModel, Valdmark paint). The main menu looks at
## it; later the home base of the landing missions.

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


func build(p_mw: MountainWorld) -> void:
	mw = p_mw
	for c in get_children():
		c.queue_free()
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
	_park_plane(center + side * 70.0 - dir * 40.0)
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
func _park_plane(at: Vector3) -> void:
	plane = VoxelModel.new().setup(0, "bf109")
	plane.add_number("7")
	add_child(plane)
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
	plane.add_child(gm)
	# rest on the main wheels' contact point
	var yaw := atan2(dir.x, dir.z) + 2.6
	var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
	var contact := Vector3(0, main_y - wheel_r, main_z) * VoxelPlane.SCALE
	at.y = _gy(at.x, at.z) + 0.6
	var origin := at - b * contact
	plane.position = origin
	plane.basis = b.scaled(Vector3.ONE * VoxelPlane.SCALE)
	_plane_at = origin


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
