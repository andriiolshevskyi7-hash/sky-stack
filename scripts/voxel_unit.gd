class_name VoxelUnit
extends RefCounted
## Voxel ground units for the winter front (same pixel-voxel look as the
## planes, much coarser - they are seen from the air): two tanks, a cargo
## truck, a jeep, an infantry squad behind sandbags, a field howitzer and a
## heavy flak gun. Neutral greys, no markings.
##
## Each type is a list of primitives in metres (forward -Z, up +Y, ground at
## y = 0), voxelised into three parts: BODY, TURRET (turns about pivot "t")
## and GUN (turns with the turret, elevates about pivot "g"). Same vertex
## format as VoxelPlane (UV = face, material; COLOR = shade, AO), drawn by
## shaders/voxel_unit.gdshader. Prebuilt into assets/units by
## tools/build_voxels.gd (fine + coarse); built on the fly if missing.

const VERSION := 2
const V := 0.1 # fine voxel (m)
const V_LO := 0.25 # coarse voxel, far away
## World scale: same exaggeration as the planes (a 9.3 m fighter = 40 units).
const SCALE := VoxelPlane.SCALE

enum { CAMO_A, CAMO_B, DARK, STEEL, CANVAS, WHEEL, SKIN, UNIFORM, GLASS, HELMET, SAND, EXHAUST, WOOD, LIGHT }
enum { BODY, TURRET, GUN }
const PARTS := 3
const AIR := -1

const KINDS := ["tank_m", "tank_h", "truck", "jeep", "infantry", "howitzer", "flak"]

## Per type: grid extents in metres [min, max], turret pivot t, gun pivot g,
## the gun's muzzle (in the gun part's frame), the hit radius (m).
const CFG := {
	"tank_m": {"lo": Vector3(-1.7, 0, -5.0), "hi": Vector3(1.7, 2.6, 3.2), "t": Vector3(0, 1.5, -0.7), "g": Vector3(0, 1.95, -1.65), "muzzle": Vector3(0, 1.95, -4.75), "r": 3.2},
	"tank_h": {"lo": Vector3(-1.95, 0, -6.6), "hi": Vector3(1.95, 3.1, 3.3), "t": Vector3(0, 1.9, -0.1), "g": Vector3(0, 2.35, -1.55), "muzzle": Vector3(0, 2.35, -6.3), "r": 3.6},
	"truck": {"lo": Vector3(-1.25, 0, -3.2), "hi": Vector3(1.25, 2.8, 3.1), "t": Vector3.ZERO, "g": Vector3.ZERO, "muzzle": Vector3.ZERO, "r": 3.0},
	"jeep": {"lo": Vector3(-0.95, 0, -2.1), "hi": Vector3(0.95, 1.8, 2.2), "t": Vector3.ZERO, "g": Vector3.ZERO, "muzzle": Vector3.ZERO, "r": 2.0},
	"infantry": {"lo": Vector3(-4.2, 0, -3.4), "hi": Vector3(4.2, 1.9, 3.0), "t": Vector3.ZERO, "g": Vector3.ZERO, "muzzle": Vector3.ZERO, "r": 3.8},
	"howitzer": {"lo": Vector3(-1.4, 0, -3.6), "hi": Vector3(1.4, 2.6, 4.3), "t": Vector3.ZERO, "g": Vector3(0, 1.1, 0.1), "muzzle": Vector3(0, 1.1, -3.3), "r": 2.8},
	"flak": {"lo": Vector3(-3.4, 0, -5.6), "hi": Vector3(3.4, 3.2, 3.4), "t": Vector3(0, 1.4, 0), "g": Vector3(0, 2.0, 0.3), "muzzle": Vector3(0, 2.0, -5.1), "r": 3.2},
}

static var _cache := {} # "kind:lo" -> [ArrayMesh body, turret, gun]


static func _path(k: String, lo: bool) -> String:
	return "res://assets/units/unit_%s%s.res" % [k, "_lo" if lo else ""]


## [body, turret, gun] meshes (fine or coarse). Loads the prebuilt pack, or
## voxelises now (slow) when it is missing or out of date.
static func meshes(k: String, lo := false) -> Array:
	var key := "%s:%d" % [k, int(lo)]
	if _cache.has(key):
		return _cache[key]
	var pack: ArrayMesh = null
	var p := _path(k, lo)
	if ResourceLoader.exists(p):
		var r = load(p)
		if r is ArrayMesh and int(r.get_meta("version", -1)) == VERSION:
			pack = r
	if pack == null:
		pack = build_pack(k, lo)
	var out: Array = []
	for i in PARTS:
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, pack.surface_get_arrays(i))
		out.append(m)
	_cache[key] = out
	return out


## All parts in one ArrayMesh (surface i = part i), tagged with VERSION.
static func build_pack(k: String, lo := false) -> ArrayMesh:
	var u := VoxelUnit.new()
	var parts := u.build(k, V_LO if lo else V)
	var pack := ArrayMesh.new()
	for arr: Array in parts:
		pack.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	pack.set_meta("version", VERSION)
	return pack


static func triangles(k: String, lo := false) -> int:
	var n := 0
	for m: ArrayMesh in meshes(k, lo):
		n += m.surface_get_array_len(0) / 3
	return n


# ------------------------------------------------------------ primitives
# ["box", lo, hi, mat, part, cuts]   cuts: [Vector4(nx, ny, nz, d)], keep n.p <= d
# ["cyl", axis, centre, r, half_len, mat, part]
# ["seg", a, b, r, mat, part]        capsule (barrels, trails, limbs)
# ["sph", centre, r, mat, part]
# mat AIR carves.

static func _box(lo: Vector3, hi: Vector3, m: int, p := BODY, cuts: Array = []) -> Array:
	return ["box", lo, hi, m, p, cuts]


static func _cyl(axis: int, c: Vector3, r: float, hl: float, m: int, p := BODY) -> Array:
	return ["cyl", axis, c, r, hl, m, p]


static func _seg(a: Vector3, b: Vector3, r: float, m: int, p := BODY) -> Array:
	return ["seg", a, b, r, m, p]


static func _sph(c: Vector3, r: float, m: int, p := BODY) -> Array:
	return ["sph", c, r, m, p]


## Road wheels / tyres along one side (axis X discs).
static func _wheels(out: Array, x: float, w: float, y: float, r: float, zs: Array, m := WHEEL) -> void:
	for z: float in zs:
		out.append(_cyl(0, Vector3(x, y, z), r, w * 0.5, m))
		out.append(_cyl(0, Vector3(x + signf(x) * w * 0.5, y, z), r * 0.35, 0.06, STEEL))


static func _soldier(out: Array, at: Vector3, yaw: float, pose: int) -> void:
	# pose 0 standing, 1 kneeling, 2 prone; slightly stocky so a soldier
	# still reads as one from the air
	var b := Basis(Vector3.UP, yaw)
	var f := b * Vector3(0, 0, -1)
	var r := b * Vector3(1, 0, 0)
	if pose == 2:
		out.append(_seg(at + Vector3(0, 0.2, 0) - f * 0.55, at + Vector3(0, 0.2, 0) + f * 0.35, 0.22, UNIFORM))
		out.append(_seg(at + Vector3(0, 0.12, 0) + f * 0.35 + r * 0.15, at + Vector3(0, 0.12, 0) + f * 1.1 + r * 0.25, 0.11, UNIFORM))
		out.append(_seg(at + Vector3(0, 0.12, 0) + f * 0.35 - r * 0.15, at + Vector3(0, 0.12, 0) + f * 1.1 - r * 0.3, 0.11, UNIFORM))
		out.append(_sph(at + Vector3(0, 0.3, 0) - f * 0.8, 0.15, SKIN))
		out.append(_sph(at + Vector3(0, 0.38, 0) - f * 0.78, 0.19, HELMET))
		out.append(_seg(at + Vector3(0, 0.25, 0) - f * 0.7 + r * 0.25, at + Vector3(0, 0.25, 0) - f * 1.7 + r * 0.2, 0.05, WOOD))
		return
	var hip := 0.9 if pose == 0 else 0.55
	if pose == 0:
		out.append(_seg(at + r * 0.13, at + r * 0.13 + Vector3(0, hip, 0), 0.12, UNIFORM))
		out.append(_seg(at - r * 0.13, at - r * 0.13 + Vector3(0, hip, 0), 0.12, UNIFORM))
	else:
		out.append(_seg(at + r * 0.15 - f * 0.45 + Vector3(0, 0.1, 0), at + r * 0.15 - f * 0.4 + Vector3(0, hip, 0), 0.12, UNIFORM))
		out.append(_seg(at - r * 0.15 + f * 0.35 + Vector3(0, 0.1, 0), at - r * 0.15 + Vector3(0, hip, 0), 0.12, UNIFORM))
	var hp := at + Vector3(0, hip, 0)
	var sh := hp + Vector3(0, 0.55, 0)
	# torso + greatcoat skirt + shoulders
	out.append(_seg(hp, sh, 0.21, UNIFORM))
	out.append(_seg(hp - r * 0.1 + Vector3(0, -0.15, 0), hp + r * 0.1 + Vector3(0, -0.15, 0), 0.2, UNIFORM))
	out.append(_seg(sh - r * 0.22, sh + r * 0.22, 0.13, UNIFORM))
	# arms forward to the rifle
	out.append(_seg(sh + r * 0.26, sh + r * 0.12 - f * 0.35 - Vector3(0, 0.2, 0), 0.08, UNIFORM))
	out.append(_seg(sh - r * 0.26, sh - r * 0.05 - f * 0.4 - Vector3(0, 0.1, 0), 0.08, UNIFORM))
	out.append(_seg(sh + r * 0.15 - f * 0.4 - Vector3(0, 0.25, 0), sh - r * 0.1 - f * 0.75 + Vector3(0, 0.15, 0), 0.05, WOOD))
	# head, helmet brim
	out.append(_sph(sh + Vector3(0, 0.25, 0), 0.15, SKIN))
	out.append(_sph(sh + Vector3(0, 0.33, 0) + f * 0.02, 0.19, HELMET))
	out.append(_cyl(1, sh + Vector3(0, 0.27, 0), 0.22, 0.04, HELMET))
	out.append(_sph(sh + Vector3(0, 0.22, 0) - f * 0.12, 0.1, SKIN))


static func shapes(k: String) -> Array:
	var s: Array = []
	match k:
		"tank_m":
			# tracks + road wheels
			for sx in [-1.0, 1.0]:
				var x0 := 1.05 if sx > 0 else -1.55
				s.append(_box(Vector3(x0, 0, -3.1), Vector3(x0 + 0.5, 0.9, 3.0), DARK, BODY, [Vector4(0, 1, -0.9, 3.24), Vector4(0, 1, 0.9, 3.15)]))
				_wheels(s, 1.56 * sx, 0.12, 0.42, 0.38, [-2.2, -1.1, 0.0, 1.1, 2.2], WHEEL)
			# hull with sloped glacis, sloped sides and rear
			s.append(_box(Vector3(-1.5, 0.75, -3.15), Vector3(1.5, 1.55, 3.0), CAMO_A, BODY,
				[Vector4(0, 1, -0.6, 2.69), Vector4(1, 0.54, 0, 1.99), Vector4(-1, 0.54, 0, 1.99), Vector4(0, 1, 1.08, 4.14)]))
			s.append(_box(Vector3(-0.5, 1.5, 1.6), Vector3(0.5, 1.6, 2.6), DARK)) # engine grille
			s.append(_cyl(2, Vector3(0.6, 1.0, 3.0), 0.1, 0.12, EXHAUST))
			s.append(_cyl(2, Vector3(-0.6, 1.0, 3.0), 0.1, 0.12, EXHAUST))
			s.append(_box(Vector3(0.45, 1.35, -2.75), Vector3(0.75, 1.55, -2.55), STEEL)) # hull MG
			s.append(_box(Vector3(-1.45, 1.5, 0.3), Vector3(-1.1, 1.75, 1.4), CAMO_B)) # fuel tank
			# turret: six-sided, sloped
			s.append(_box(Vector3(-1.05, 1.5, -1.75), Vector3(1.05, 2.3, 0.4), CAMO_A, TURRET,
				[Vector4(0.5, 1, 0, 2.62), Vector4(-0.5, 1, 0, 2.62), Vector4(0.6, 0, -0.8, 1.45), Vector4(-0.6, 0, -0.8, 1.45), Vector4(0, 1, -0.4, 2.85)]))
			s.append(_cyl(1, Vector3(-0.4, 2.35, -0.2), 0.32, 0.1, CAMO_B, TURRET)) # cupola
			s.append(_box(Vector3(-0.35, 1.7, -1.95), Vector3(0.35, 2.15, -1.6), CAMO_B, GUN)) # mantlet
			s.append(_seg(Vector3(0, 1.95, -1.8), Vector3(0, 1.95, -4.75), 0.09, STEEL, GUN))
		"tank_h":
			for sx in [-1.0, 1.0]:
				var x0 := 1.25 if sx > 0 else -1.85
				s.append(_box(Vector3(x0, 0, -3.3), Vector3(x0 + 0.6, 1.05, 3.1), DARK, BODY,
					[Vector4(0, 1, -1.2, 4.9), Vector4(0, 1, 1.2, 4.6)]))
				_wheels(s, 1.86 * sx, 0.12, 0.5, 0.42, [-2.4, -1.6, -0.8, 0.0, 0.8, 1.6, 2.4], WHEEL)
				_wheels(s, 1.8 * sx, 0.1, 0.5, 0.42, [-2.0, -1.2, -0.4, 0.4, 1.2, 2.0], CAMO_B)
			# boxy hull, superstructure over the tracks
			s.append(_box(Vector3(-1.9, 0.9, -3.3), Vector3(1.9, 1.95, 3.1), CAMO_A, BODY, [Vector4(0, 1, -0.3, 2.85), Vector4(0, 1, 0.35, 3.0)]))
			s.append(_box(Vector3(-1.3, 0.5, -3.35), Vector3(1.3, 1.1, -2.8), CAMO_B)) # lower nose plate
			s.append(_box(Vector3(-1.9, 1.85, -3.1), Vector3(-1.65, 2.0, 3.0), CAMO_B)) # fenders
			s.append(_box(Vector3(1.65, 1.85, -3.1), Vector3(1.9, 2.0, 3.0), CAMO_B))
			s.append(_box(Vector3(-0.9, 1.9, 1.7), Vector3(0.9, 2.02, 2.8), DARK))
			s.append(_cyl(1, Vector3(0.55, 2.2, 3.0), 0.12, 0.3, EXHAUST))
			s.append(_cyl(1, Vector3(-0.55, 2.2, 3.0), 0.12, 0.3, EXHAUST))
			s.append(_box(Vector3(-1.1, 1.9, -3.3), Vector3(-0.6, 2.1, -2.95), STEEL)) # driver visor
			# horseshoe turret
			s.append(_cyl(1, Vector3(0, 2.33, 0.05), 1.45, 0.43, CAMO_A, TURRET))
			s.append(_box(Vector3(-1.45, 1.9, -1.5), Vector3(1.45, 2.76, 0.0), CAMO_A, TURRET))
			s.append(_box(Vector3(-1.6, 2.0, -2.0), Vector3(1.6, 2.8, 1.6), AIR, TURRET, [Vector4(1, 0, 0, -1.25)]))
			s.append(_box(Vector3(-1.6, 2.0, -2.0), Vector3(1.6, 2.8, 1.6), AIR, TURRET, [Vector4(-1, 0, 0, -1.25)]))
			s.append(_box(Vector3(-0.8, 1.9, 1.45), Vector3(0.8, 2.6, 1.85), CAMO_B, TURRET)) # stowage bin
			s.append(_cyl(1, Vector3(-0.55, 2.86, 0.45), 0.36, 0.12, CAMO_B, TURRET))
			s.append(_box(Vector3(-0.5, 1.95, -1.85), Vector3(0.5, 2.7, -1.45), CAMO_B, GUN)) # mantlet
			s.append(_seg(Vector3(0, 2.35, -1.8), Vector3(0, 2.35, -6.1), 0.1, STEEL, GUN))
			s.append(_cyl(2, Vector3(0, 2.35, -6.2), 0.17, 0.14, STEEL, GUN)) # muzzle brake
		"truck":
			# canvas tilt first: its lower half is carved away, then the chassis
			s.append(_cyl(2, Vector3(0, 1.45, 1.2), 1.15, 1.75, CANVAS))
			s.append(_box(Vector3(-1.3, 0.0, -0.6), Vector3(1.3, 1.3, 3.05), AIR))
			_wheels(s, 1.0, 0.25, 0.47, 0.47, [-1.9], WHEEL)
			_wheels(s, -1.0, 0.25, 0.47, 0.47, [-1.9], WHEEL)
			_wheels(s, 1.0, 0.4, 0.47, 0.47, [1.15, 2.1], WHEEL)
			_wheels(s, -1.0, 0.4, 0.47, 0.47, [1.15, 2.1], WHEEL)
			s.append(_box(Vector3(-0.5, 0.5, -2.9), Vector3(0.5, 0.75, 2.9), DARK)) # frame
			s.append(_box(Vector3(-1.2, 0.85, -0.6), Vector3(1.2, 1.35, 3.0), WOOD)) # cargo bed
			s.append(_box(Vector3(-1.05, 0.95, -2.5), Vector3(1.05, 1.05, -1.4), CAMO_B)) # mudguards
			s.append(_box(Vector3(-0.6, 0.75, -3.05), Vector3(0.6, 1.5, -1.75), CAMO_A, BODY, [Vector4(0.6, 1, 0, 1.72), Vector4(-0.6, 1, 0, 1.72)])) # bonnet
			s.append(_box(Vector3(-0.62, 0.78, -3.12), Vector3(0.62, 1.35, -3.02), DARK)) # grille
			s.append(_box(Vector3(-1.0, 0.8, -1.8), Vector3(1.0, 2.15, -0.7), CAMO_A, BODY, [Vector4(0, 1, -0.35, 2.75)])) # cab
			s.append(_box(Vector3(-0.9, 1.55, -1.86), Vector3(0.9, 1.98, -1.78), GLASS))
			s.append(_box(Vector3(-1.06, 1.5, -1.55), Vector3(1.06, 1.85, -1.0), GLASS))
			s.append(_box(Vector3(-0.3, 0.9, -3.15), Vector3(0.3, 1.0, -3.1), LIGHT))
		"jeep":
			_wheels(s, 0.75, 0.2, 0.36, 0.36, [-1.25, 1.2], WHEEL)
			_wheels(s, -0.75, 0.2, 0.36, 0.36, [-1.25, 1.2], WHEEL)
			s.append(_box(Vector3(-0.8, 0.4, -2.0), Vector3(0.8, 1.05, 1.9), CAMO_A, BODY,
				[Vector4(0, 1, -0.55, 1.8), Vector4(0.4, 1, 0, 1.3), Vector4(-0.4, 1, 0, 1.3), Vector4(0, 1, 0.35, 1.65)]))
			s.append(_box(Vector3(-0.66, 0.75, -0.6), Vector3(0.66, 1.2, 1.55), AIR)) # open tub
			s.append(_box(Vector3(-0.6, 0.55, 0.85), Vector3(0.6, 0.95, 1.3), DARK)) # rear seat
			s.append(_box(Vector3(-0.6, 0.55, -0.35), Vector3(0.6, 0.85, 0.1), DARK)) # front seats
			s.append(_box(Vector3(-0.72, 1.0, -0.66), Vector3(0.72, 1.45, -0.58), GLASS)) # windscreen
			s.append(_box(Vector3(-0.72, 1.4, -0.68), Vector3(0.72, 1.48, -0.56), STEEL))
			s.append(_cyl(2, Vector3(0, 0.95, 1.95), 0.33, 0.08, WHEEL)) # spare
			s.append(_box(Vector3(-0.25, 0.75, -2.08), Vector3(0.25, 0.92, -2.0), LIGHT))
			for x in [-0.33, 0.33]:
				var at := Vector3(x, 0.6, -0.15)
				s.append(_seg(at, at + Vector3(0, 0.55, 0), 0.19, UNIFORM))
				s.append(_sph(at + Vector3(0, 0.73, 0), 0.12, SKIN))
				s.append(_sph(at + Vector3(0, 0.8, 0.0), 0.14, HELMET))
		"infantry":
			# a squad dug in behind a sandbag arc, facing -Z
			for i in 15:
				var a := lerpf(-1.25, 1.25, i / 14.0)
				var c := Vector3(sin(a) * 3.6, 0.0, -cos(a) * 3.0 + 0.4)
				var tang := Vector3(cos(a), 0, sin(a) * 0.83).normalized()
				s.append(_seg(c - tang * 0.32 + Vector3(0, 0.18, 0), c + tang * 0.32 + Vector3(0, 0.18, 0), 0.19, SAND))
				if i % 2 == 0:
					s.append(_seg(c - tang * 0.3 + Vector3(0, 0.5, 0), c + tang * 0.3 + Vector3(0, 0.5, 0), 0.17, SAND))
			var spots := [[Vector3(-2.2, 0, -1.6), 0.2, 1], [Vector3(-0.8, 0, -2.2), 0.0, 0], [Vector3(0.6, 0, -2.3), -0.1, 1],
				[Vector3(2.1, 0, -1.7), -0.3, 0], [Vector3(-1.4, 0, 0.6), 0.4, 2], [Vector3(1.3, 0, 0.9), -0.2, 0], [Vector3(3.2, 0, 1.2), -0.6, 1]]
			for sp: Array in spots:
				_soldier(s, sp[0], sp[1], sp[2])
			# machine gun on the parapet
			s.append(_seg(Vector3(0.0, 0.85, -2.9), Vector3(0.0, 0.85, -3.35), 0.05, STEEL))
			s.append(_box(Vector3(-0.12, 0.72, -2.95), Vector3(0.12, 0.92, -2.55), STEEL))
		"howitzer":
			for sx in [-1.0, 1.0]:
				s.append(_cyl(0, Vector3(1.05 * sx, 0.65, 0.2), 0.65, 0.1, WHEEL))
				s.append(_cyl(0, Vector3(1.05 * sx, 0.65, 0.2), 0.42, 0.13, CAMO_B))
				s.append(_cyl(0, Vector3(1.05 * sx, 0.65, 0.2), 0.12, 0.17, STEEL))
				# split trail spread out behind
				s.append(_seg(Vector3(0.25 * sx, 0.55, 0.5), Vector3(1.3 * sx, 0.1, 4.1), 0.13, CAMO_A))
				s.append(_box(Vector3(1.3 * sx - 0.18, 0.0, 3.95), Vector3(1.3 * sx + 0.18, 0.2, 4.25), DARK))
			s.append(_cyl(0, Vector3(0, 0.65, 0.2), 0.1, 1.0, STEEL)) # axle
			s.append(_box(Vector3(-0.35, 0.6, -0.3), Vector3(0.35, 1.0, 0.7), CAMO_A)) # cradle mount
			s.append(_box(Vector3(-1.2, 0.55, -0.55), Vector3(1.2, 1.75, -0.42), CAMO_A, BODY, [Vector4(0.45, 1, 0, 2.05), Vector4(-0.45, 1, 0, 2.05)])) # shield
			s.append(_box(Vector3(-0.22, 1.0, -0.6), Vector3(0.22, 1.3, -0.37), AIR))
			s.append(_box(Vector3(-0.3, 0.88, -0.6), Vector3(0.3, 1.3, 1.1), CAMO_B, GUN)) # breech + cradle
			s.append(_seg(Vector3(0, 1.1, -0.5), Vector3(0, 1.1, -3.2), 0.11, STEEL, GUN))
			s.append(_seg(Vector3(0, 0.93, -0.4), Vector3(0, 0.93, -2.0), 0.08, CAMO_B, GUN)) # recoil cylinder
			s.append(_cyl(2, Vector3(0, 1.1, -3.25), 0.16, 0.12, STEEL, GUN))
		"flak":
			# cruciform platform with outrigger pads
			s.append(_box(Vector3(-0.35, 0.25, -3.4), Vector3(0.35, 0.6, 3.2), CAMO_A))
			s.append(_box(Vector3(-3.3, 0.25, -0.3), Vector3(3.3, 0.6, 0.3), CAMO_A))
			for p in [Vector3(0, 0, -3.25), Vector3(0, 0, 3.05), Vector3(-3.15, 0, 0), Vector3(3.15, 0, 0)]:
				s.append(_cyl(1, p + Vector3(0, 0.12, 0), 0.38, 0.12, DARK))
			s.append(_cyl(1, Vector3(0, 0.95, 0), 0.55, 0.45, CAMO_B)) # pedestal
			# carriage + shield (turns)
			s.append(_box(Vector3(-0.85, 1.4, -0.9), Vector3(0.85, 1.85, 1.2), CAMO_A, TURRET))
			s.append(_box(Vector3(-0.6, 1.8, -0.4), Vector3(-0.35, 2.4, 0.9), CAMO_A, TURRET))
			s.append(_box(Vector3(0.35, 1.8, -0.4), Vector3(0.6, 2.4, 0.9), CAMO_A, TURRET))
			s.append(_box(Vector3(-1.3, 1.4, -1.25), Vector3(1.3, 2.75, -1.12), CAMO_A, TURRET, [Vector4(0.5, 1, 0, 2.95), Vector4(-0.5, 1, 0, 2.95)]))
			s.append(_box(Vector3(-0.25, 1.75, -1.3), Vector3(0.25, 2.25, -1.05), AIR, TURRET))
			# long barrel + recuperator (elevates)
			s.append(_box(Vector3(-0.3, 1.75, -0.6), Vector3(0.3, 2.25, 1.4), CAMO_B, GUN))
			s.append(_seg(Vector3(0, 2.0, -0.6), Vector3(0, 2.0, -5.1), 0.1, STEEL, GUN))
			s.append(_seg(Vector3(0, 2.28, -0.4), Vector3(0, 2.28, -2.4), 0.09, CAMO_B, GUN))
			s.append(_cyl(2, Vector3(0, 2.0, -5.15), 0.14, 0.08, STEEL, GUN))
	return s


# ------------------------------------------------------------ voxeliser

var vs := V
var org := Vector3.ZERO
var nx := 1
var ny := 1
var nz := 1
var grid := PackedByteArray() # material, 255 = empty
var part := PackedByteArray()


func _idx(i: int, j: int, k: int) -> int:
	return (k * ny + j) * nx + i


func _occ(i: int, j: int, k: int) -> bool:
	if i < 0 or j < 0 or k < 0 or i >= nx or j >= ny or k >= nz:
		return false
	return grid[_idx(i, j, k)] != 255


func _occ_part(i: int, j: int, k: int, p: int) -> bool:
	if i < 0 or j < 0 or k < 0 or i >= nx or j >= ny or k >= nz:
		return false
	var id := _idx(i, j, k)
	return grid[id] != 255 and part[id] == p


func _pos(i: float, j: float, k: float) -> Vector3:
	return org + Vector3(i, j, k) * vs


static func _prim_aabb(pr: Array) -> AABB:
	match pr[0]:
		"box":
			return AABB(pr[1], pr[2] - pr[1])
		"cyl":
			var c: Vector3 = pr[2]
			var e := Vector3.ONE * float(pr[3])
			e[int(pr[1])] = float(pr[4])
			return AABB(c - e, e * 2.0)
		"seg":
			var r := Vector3.ONE * float(pr[3])
			var a: Vector3 = pr[1]
			var b: Vector3 = pr[2]
			var lo := Vector3(minf(a.x, b.x), minf(a.y, b.y), minf(a.z, b.z)) - r
			var hi := Vector3(maxf(a.x, b.x), maxf(a.y, b.y), maxf(a.z, b.z)) + r
			return AABB(lo, hi - lo)
		"sph":
			var r2 := Vector3.ONE * float(pr[2])
			return AABB(pr[1] - r2, r2 * 2.0)
	return AABB()


static func _inside(pr: Array, p: Vector3) -> bool:
	match pr[0]:
		"box":
			for c: Vector4 in pr[5]:
				if c.x * p.x + c.y * p.y + c.z * p.z > c.w:
					return false
			return true
		"cyl":
			var c: Vector3 = pr[2]
			var d := p - c
			var ax := int(pr[1])
			if absf(d[ax]) > float(pr[4]):
				return false
			d[ax] = 0.0
			return d.length() <= float(pr[3])
		"seg":
			var a: Vector3 = pr[1]
			var ab: Vector3 = pr[2] - a
			var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
			return p.distance_to(a + ab * t) <= float(pr[3])
		"sph":
			return p.distance_to(pr[1]) <= float(pr[2])
	return false


static func _mat_of(pr: Array) -> int:
	match pr[0]:
		"box":
			return pr[3]
		"cyl":
			return pr[5]
		"seg":
			return pr[4]
	return pr[3] # sph


static func _part_of(pr: Array) -> int:
	match pr[0]:
		"box":
			return pr[4]
		"cyl":
			return pr[6]
		"seg":
			return pr[5]
	return pr[4]


## Soft blotchy camouflage: dark patches over the base grey.
static func _blot(p: Vector3) -> bool:
	var n := sin(p.x * 1.9 + 0.7) * sin(p.z * 1.3 + 2.1) + 0.6 * sin(p.x * 0.7 - p.z * 2.3 + p.y * 1.7) + 0.35 * sin(p.z * 3.1 + p.y * 2.9)
	return n > 0.62


static func _grain(i: int, j: int, k: int) -> float:
	var h := (i * 73856093) ^ (j * 19349663) ^ (k * 83492791)
	return 0.93 + 0.07 * float(absi(h) % 1000) / 1000.0


## Arrays (one per part) for Mesh.add_surface_from_arrays.
func build(k: String, voxel: float) -> Array:
	vs = voxel
	var c: Dictionary = CFG[k]
	org = c["lo"]
	var ext: Vector3 = c["hi"] - c["lo"]
	nx = int(ceil(ext.x / vs))
	ny = int(ceil(ext.y / vs))
	nz = int(ceil(ext.z / vs))
	grid.resize(nx * ny * nz)
	grid.fill(255)
	part.resize(nx * ny * nz)
	part.fill(0)
	for pr: Array in shapes(k):
		var bb := _prim_aabb(pr)
		var i0 := clampi(int(floor((bb.position.x - org.x) / vs)), 0, nx - 1)
		var j0 := clampi(int(floor((bb.position.y - org.y) / vs)), 0, ny - 1)
		var k0 := clampi(int(floor((bb.position.z - org.z) / vs)), 0, nz - 1)
		var i1 := clampi(int(ceil((bb.end.x - org.x) / vs)), 0, nx - 1)
		var j1 := clampi(int(ceil((bb.end.y - org.y) / vs)), 0, ny - 1)
		var k1 := clampi(int(ceil((bb.end.z - org.z) / vs)), 0, nz - 1)
		var m := _mat_of(pr)
		var pp := _part_of(pr)
		for kk in range(k0, k1 + 1):
			for jj in range(j0, j1 + 1):
				for ii in range(i0, i1 + 1):
					if _inside(pr, _pos(ii + 0.5, jj + 0.5, kk + 0.5)):
						var id := _idx(ii, jj, kk)
						grid[id] = 255 if m == AIR else (CAMO_B if m == CAMO_A and _blot(_pos(ii + 0.5, jj + 0.5, kk + 0.5)) else m)
						part[id] = pp
	var res: Array = []
	for p in PARTS:
		res.append(_mesh_part(p))
	return res


const DIRS := [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]


func _mesh_part(p: int) -> Array:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var uvs := PackedVector2Array()
	for k in nz:
		for j in ny:
			for i in nx:
				var id := _idx(i, j, k)
				var m := grid[id]
				if m == 255 or part[id] != p:
					continue
				var shd := _grain(i, j, k)
				for di in 6:
					var d: Vector3i = DIRS[di]
					if _occ_part(i + d.x, j + d.y, k + d.z, p):
						continue
					_face(i, j, k, d, di, m, shd, verts, norms, cols, uvs)
	if verts.is_empty():
		# empty part (no turret): one degenerate triangle keeps the surface
		for q in 3:
			verts.append(Vector3.ZERO)
			norms.append(Vector3.UP)
			cols.append(Color(1, 1, 1, 1))
			uvs.append(Vector2(2, 0))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_TEX_UV] = uvs
	return arr


func _face(i: int, j: int, k: int, d: Vector3i, di: int, m: int, shd: float,
		verts: PackedVector3Array, norms: PackedVector3Array, cols: PackedColorArray, uvs: PackedVector2Array) -> void:
	var a := 0 if d.x != 0 else (1 if d.y != 0 else 2)
	var ua := (a + 1) % 3
	var va := (a + 2) % 3
	var c := [i, j, k]
	var front := [i + d.x, j + d.y, k + d.z]
	var plane: float = c[a] + (1.0 if (d.x + d.y + d.z) > 0 else 0.0)
	var corners: Array[Vector3] = []
	var ao: Array[float] = []
	for q in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
		var pp := [0.0, 0.0, 0.0]
		pp[a] = plane
		pp[ua] = float(c[ua] + q.x)
		pp[va] = float(c[va] + q.y)
		corners.append(_pos(pp[0], pp[1], pp[2]))
		var su := 1 if q.x == 1 else -1
		var sv := 1 if q.y == 1 else -1
		var n1 := front.duplicate()
		n1[ua] += su
		var n2 := front.duplicate()
		n2[va] += sv
		var n3 := front.duplicate()
		n3[ua] += su
		n3[va] += sv
		var s1 := _occ(n1[0], n1[1], n1[2])
		var s2 := _occ(n2[0], n2[1], n2[2])
		var s3 := _occ(n3[0], n3[1], n3[2])
		var lvl := 0 if (s1 and s2) else 3 - int(s1) - int(s2) - int(s3)
		ao.append(0.84 + 0.0533 * lvl) # soft: sloped plates do not read as stairs
	var order := [0, 1, 2, 0, 2, 3] if ao[0] + ao[2] >= ao[1] + ao[3] else [0, 1, 3, 1, 2, 3]
	if (d.x + d.y + d.z) > 0:
		order.reverse()
	var n := Vector3(d)
	for o in order:
		verts.append(corners[o])
		norms.append(n)
		cols.append(Color(shd, shd, shd, ao[o]))
		uvs.append(Vector2(di, m))
