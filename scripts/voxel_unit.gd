class_name VoxelUnit
extends RefCounted
## Voxel ground units for the winter front (same pixel-voxel look as the
## planes, much coarser - they are seen from the air): a medium and a heavy
## tank, a 6x6 cargo truck, an open jeep, a twin AA cannon dug into a trench
## pit, a concrete machine-gun pillbox and a field howitzer. Neutral greys,
## no markings.
##
## Each type is a list of primitives in metres (forward -Z, up +Y, ground at
## y = 0), voxelised into three parts: BODY, TURRET (turns about pivot "t")
## and GUN (turns with the turret, elevates about pivot "g"). Same vertex
## format as VoxelPlane (UV = face, material; COLOR = shade, AO), drawn by
## shaders/voxel_unit.gdshader. Prebuilt into assets/units by
## tools/build_voxels.gd (fine + coarse); built on the fly if missing.

const VERSION := 4
const V := 0.1 # fine voxel (m)
const V_LO := 0.25 # coarse voxel, far away
## World scale: same exaggeration as the planes (a 9.3 m fighter = 40 units).
const SCALE := VoxelPlane.SCALE

enum { CAMO_A, CAMO_B, DARK, STEEL, CANVAS, WHEEL, EARTH, CONCRETE, GLASS, SNOW, SAND, EXHAUST, WOOD, LIGHT }
enum { BODY, TURRET, GUN }
const PARTS := 3
const AIR := -1

const KINDS := ["tank_m", "tank_h", "truck", "jeep", "aa", "pillbox", "howitzer"]
## Village scenery (not targets): log house, barn, church, burnt-out house.
const SCENERY := ["house", "barn", "church", "ruin"]
const ALL := ["tank_m", "tank_h", "truck", "jeep", "aa", "pillbox", "howitzer", "house", "barn", "church", "ruin"]

## Per type: grid extents in metres [min, max], turret pivot t, gun pivot g,
## the gun's muzzle (in the gun part's frame), the hit radius (m).
const CFG := {
	"tank_m": {"lo": Vector3(-1.7, 0, -4.7), "hi": Vector3(1.7, 2.6, 3.2), "t": Vector3(0, 1.58, -0.7), "g": Vector3(0, 1.97, -1.9), "muzzle": Vector3(0, 1.97, -4.55), "r": 3.1},
	"tank_h": {"lo": Vector3(-1.95, 0, -6.6), "hi": Vector3(1.95, 3.1, 3.3), "t": Vector3(0, 1.9, -0.1), "g": Vector3(0, 2.35, -1.55), "muzzle": Vector3(0, 2.35, -6.3), "r": 3.6},
	"truck": {"lo": Vector3(-1.3, 0, -3.35), "hi": Vector3(1.3, 2.95, 3.3), "t": Vector3.ZERO, "g": Vector3.ZERO, "muzzle": Vector3.ZERO, "r": 3.1},
	"jeep": {"lo": Vector3(-0.9, 0, -1.9), "hi": Vector3(0.9, 1.6, 1.9), "t": Vector3.ZERO, "g": Vector3.ZERO, "muzzle": Vector3.ZERO, "r": 1.8},
	"aa": {"lo": Vector3(-4.4, 0, -4.4), "hi": Vector3(4.4, 2.0, 8.3), "t": Vector3(0, 0.85, 0.1), "g": Vector3(0, 1.2, 0.0), "muzzle": Vector3(0, 1.2, -2.95), "r": 4.2},
	"pillbox": {"lo": Vector3(-3.6, 0, -3.0), "hi": Vector3(3.6, 2.1, 3.1), "t": Vector3.ZERO, "g": Vector3.ZERO, "muzzle": Vector3(0, 1.18, -2.5), "r": 3.4},
	"howitzer": {"lo": Vector3(-1.5, 0, -5.2), "hi": Vector3(1.5, 2.0, 4.9), "t": Vector3.ZERO, "g": Vector3(0, 1.15, 0.2), "muzzle": Vector3(0, 1.15, -5.0), "r": 2.8},
	"house": {"lo": Vector3(-3.4, 0, -4.0), "hi": Vector3(3.4, 5.6, 4.0), "t": Vector3.ZERO, "g": Vector3.ZERO, "muzzle": Vector3.ZERO, "r": 4.0},
	"barn": {"lo": Vector3(-4.2, 0, -7.0), "hi": Vector3(4.2, 5.6, 7.0), "t": Vector3.ZERO, "g": Vector3.ZERO, "muzzle": Vector3.ZERO, "r": 6.5},
	"church": {"lo": Vector3(-3.6, 0, -5.6), "hi": Vector3(3.6, 14.8, 7.7), "t": Vector3.ZERO, "g": Vector3.ZERO, "muzzle": Vector3.ZERO, "r": 6.5},
	"ruin": {"lo": Vector3(-3.0, 0, -3.8), "hi": Vector3(3.0, 4.5, 3.8), "t": Vector3.ZERO, "g": Vector3.ZERO, "muzzle": Vector3.ZERO, "r": 4.0},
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
	# buildings are big plain blocks: coarser voxels keep them cheap
	var big := SCENERY.has(k)
	var parts := u.build(k, (0.5 if big else V_LO) if lo else (0.2 if big else V))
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


## Earth parapet ring (trench pit) with a dark floor and snow on top.
static func _pit(out: Array, c: Vector3, r_in: float, r_out: float, h: float) -> void:
	out.append(_cyl(1, c + Vector3(0, h * 0.5, 0), r_out, h * 0.5, EARTH))
	out.append(_cyl(1, c + Vector3(0, h * 0.5, 0), r_out - 0.35, h * 0.5 + 0.06, SNOW))
	out.append(_cyl(1, c + Vector3(0, h * 0.5, 0), r_out + 0.1, h * 0.5 - 0.12, EARTH))
	out.append(_cyl(1, c + Vector3(0, h * 0.5 + 0.1, 0), r_in, h * 0.5 + 0.2, AIR))
	out.append(_cyl(1, c + Vector3(0, 0.08, 0), r_in, 0.07, EARTH)) # trodden floor


## Straight trench from a to b: two snowy earth parapets with the dark,
## trodden floor between them (the terrain cannot be dug, so the floor sits
## on the ground).
static func _trench(out: Array, a: Vector3, b: Vector3, w: float) -> void:
	var d := (b - a).normalized()
	var side := Vector3(d.z, 0, -d.x)
	for sx in [-1.0, 1.0]:
		var o: Vector3 = side * sx * (w * 0.5 + 0.4)
		out.append(_seg(a + o + Vector3(0, 0.1, 0), b + o + Vector3(0, 0.1, 0), 0.45, EARTH))
		out.append(_seg(a + o * 1.08 + Vector3(0, 0.3, 0), b + o * 1.08 + Vector3(0, 0.3, 0), 0.26, SNOW))
	var n := int(ceil(a.distance_to(b) / 0.2))
	for i in n + 1:
		var p := a.lerp(b, float(i) / n)
		out.append(_box(p - Vector3(w * 0.5, 0, w * 0.5), p + Vector3(w * 0.5, 0.15, w * 0.5), EARTH))


static func shapes(k: String) -> Array:
	var s: Array = []
	match k:
		"tank_m":
			# medium tank (T-34 style): high tracks with five big road
			# wheels, sloped hull, six-sided turret well forward, long gun
			s.append(_box(Vector3(-1.5, 0.35, -3.0), Vector3(1.5, 1.6, 2.85), CAMO_A, BODY,
				[Vector4(1, 0.46, 0, 1.94), Vector4(-1, 0.46, 0, 1.94), Vector4(0, 1, -0.59, 2.72), Vector4(0, 1, 1.2, 4.48), Vector4(0, -0.67, -1, 2.36), Vector4(0, -0.6, 1, 2.6)]))
			for sx in [-1.0, 1.0]:
				var x0 := 1.0 if sx > 0 else -1.5
				s.append(_box(Vector3(x0, 0.02, -2.7), Vector3(x0 + 0.5, 0.95, 2.6), DARK))
				s.append(_cyl(0, Vector3(x0 + 0.25, 0.5, -2.7), 0.45, 0.25, DARK))
				s.append(_cyl(0, Vector3(x0 + 0.25, 0.5, 2.6), 0.45, 0.25, DARK))
				for z in [-1.95, -0.95, 0.05, 1.05, 2.05]:
					s.append(_cyl(0, Vector3(1.47 * sx, 0.45, z), 0.41, 0.06, WHEEL))
					s.append(_cyl(0, Vector3(1.53 * sx, 0.45, z), 0.13, 0.03, CAMO_B))
				# fender lip over the track
				s.append(_box(Vector3(1.0 if sx > 0 else -1.52, 0.92, -2.75), Vector3(1.52 if sx > 0 else -1.0, 1.0, 2.75), CAMO_A))
			s.append(_box(Vector3(-0.55, 1.45, 1.55), Vector3(0.55, 1.62, 2.45), DARK)) # engine louvres
			s.append(_box(Vector3(0.75, 1.4, 1.2), Vector3(1.3, 1.75, 2.55), CAMO_B)) # stowage box
			s.append(_cyl(2, Vector3(0.55, 0.95, 2.95), 0.1, 0.12, EXHAUST))
			s.append(_cyl(2, Vector3(-0.55, 0.95, 2.95), 0.1, 0.12, EXHAUST))
			s.append(_box(Vector3(-0.75, 1.0, -2.5), Vector3(-0.25, 1.4, -2.2), CAMO_B, BODY, [Vector4(0, 1, -0.59, 2.79)])) # driver hatch
			s.append(_sph(Vector3(0.6, 1.12, -2.55), 0.14, CAMO_B)) # hull MG ball
			s.append(_seg(Vector3(0.6, 1.12, -2.6), Vector3(0.6, 1.1, -2.95), 0.04, STEEL))
			# turret
			s.append(_box(Vector3(-1.05, 1.58, -1.85), Vector3(1.05, 2.38, 0.5), CAMO_A, TURRET,
				[Vector4(1, 0.5, 0, 1.85), Vector4(-1, 0.5, 0, 1.85), Vector4(0.55, 0, -1, 1.85), Vector4(-0.55, 0, -1, 1.85), Vector4(0, -1, 0.5, -1.38)]))
			s.append(_cyl(1, Vector3(0, 2.45, -0.35), 0.1, 0.1, CAMO_B, TURRET)) # periscope
			s.append(_box(Vector3(-0.5, 2.36, -0.1), Vector3(0.5, 2.43, 0.45), CAMO_B, TURRET)) # hatch
			s.append(_box(Vector3(-0.38, 1.72, -2.08), Vector3(0.38, 2.22, -1.78), CAMO_B, GUN)) # mantlet
			s.append(_seg(Vector3(0, 1.97, -2.0), Vector3(0, 1.97, -4.55), 0.075, STEEL, GUN))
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
			# 6x6 cargo truck: bonnet, cab, square canvas tilt over the bed
			for sx in [-1.0, 1.0]:
				s.append(_cyl(0, Vector3(0.95 * sx, 0.5, -2.25), 0.5, 0.14, WHEEL))
				s.append(_cyl(0, Vector3(1.09 * sx, 0.5, -2.25), 0.2, 0.03, CAMO_B))
				for z in [1.25, 2.45]:
					s.append(_cyl(0, Vector3(0.88 * sx, 0.5, z), 0.5, 0.22, WHEEL))
					s.append(_cyl(0, Vector3(1.1 * sx, 0.5, z), 0.2, 0.03, CAMO_B))
			s.append(_box(Vector3(-0.5, 0.55, -3.05), Vector3(0.5, 0.82, 3.1), DARK)) # frame
			s.append(_box(Vector3(-1.05, 0.5, -3.25), Vector3(1.05, 0.78, -3.05), CAMO_B)) # bumper
			s.append(_cyl(0, Vector3(0, 0.78, -3.15), 0.16, 0.3, DARK)) # winch
			s.append(_box(Vector3(-0.58, 0.82, -2.95), Vector3(0.58, 1.7, -2.82), DARK)) # grille
			for gx in [-0.42, -0.21, 0.0, 0.21, 0.42]:
				s.append(_box(Vector3(gx - 0.04, 0.85, -2.97), Vector3(gx + 0.04, 1.67, -2.9), CAMO_B))
			s.append(_box(Vector3(-0.6, 0.82, -2.85), Vector3(0.6, 1.72, -1.55), CAMO_A, BODY, [Vector4(0.6, 1, 0, 2.0), Vector4(-0.6, 1, 0, 2.0)])) # bonnet
			for sx in [-1.0, 1.0]:
				# rounded front wing over the wheel, running board
				var xa := 0.6 if sx > 0 else -1.2
				s.append(_box(Vector3(xa, 0.95, -2.95), Vector3(xa + 0.6, 1.22, -1.5), CAMO_A, BODY, [Vector4(0, 1, -0.9, 3.75)]))
				s.append(_box(Vector3(xa, 0.75, -1.55), Vector3(xa + 0.6, 0.85, -0.45), CAMO_B))
				s.append(_sph(Vector3(0.75 * sx, 1.15, -2.95), 0.13, LIGHT))
			s.append(_box(Vector3(-1.02, 0.82, -1.55), Vector3(1.02, 2.3, -0.45), CAMO_A, BODY, [Vector4(0.6, 1, 0, 2.85), Vector4(-0.6, 1, 0, 2.85), Vector4(0, 1, -0.3, 2.72)])) # cab
			s.append(_box(Vector3(-0.88, 1.65, -1.6), Vector3(-0.04, 2.1, -1.5), GLASS))
			s.append(_box(Vector3(0.04, 1.65, -1.6), Vector3(0.88, 2.1, -1.5), GLASS))
			s.append(_box(Vector3(-1.05, 1.6, -1.35), Vector3(1.05, 2.05, -0.75), GLASS, BODY, [Vector4(0.6, 1, 0, 2.85), Vector4(-0.6, 1, 0, 2.85)]))
			s.append(_box(Vector3(-0.98, 1.6, -1.35), Vector3(0.98, 2.05, -0.75), CAMO_A))
			s.append(_box(Vector3(-1.18, 0.82, -0.35), Vector3(1.18, 1.45, 3.2), CAMO_B)) # bed sides
			# square canvas tilt with hoop ribs
			s.append(_box(Vector3(-1.15, 1.4, -0.33), Vector3(1.15, 2.8, 3.15), CANVAS, BODY, [Vector4(0.5, 1, 0, 3.3), Vector4(-0.5, 1, 0, 3.3)]))
			for z in [0.4, 1.3, 2.2]:
				s.append(_box(Vector3(-1.2, 1.4, z - 0.06), Vector3(1.2, 2.85, z + 0.06), SAND, BODY, [Vector4(0.5, 1, 0, 3.36), Vector4(-0.5, 1, 0, 3.36)]))
			s.append(_box(Vector3(-1.0, 1.45, 3.1), Vector3(1.0, 2.6, 3.2), DARK)) # open back
		"jeep":
			# open 4x4 (Willys style): slotted grille, flat wings, fold-up
			# windscreen, spare wheel on the back
			for sx in [-1.0, 1.0]:
				for z in [-1.05, 1.0]:
					s.append(_cyl(0, Vector3(0.68 * sx, 0.36, z), 0.36, 0.11, WHEEL))
					s.append(_cyl(0, Vector3(0.8 * sx, 0.36, z), 0.15, 0.03, CAMO_B))
			s.append(_box(Vector3(-0.45, 0.35, -1.6), Vector3(0.45, 0.62, 1.55), DARK)) # chassis
			s.append(_box(Vector3(-0.78, 0.42, -1.82), Vector3(0.78, 0.55, -1.7), CAMO_B)) # bumper
			s.append(_box(Vector3(-0.66, 0.5, -0.5), Vector3(0.66, 1.0, 1.6), CAMO_A)) # tub
			s.append(_box(Vector3(-0.56, 0.62, -0.42), Vector3(0.56, 1.1, 1.5), AIR))
			s.append(_box(Vector3(-0.45, 0.58, -1.65), Vector3(0.45, 1.0, -0.5), CAMO_A)) # bonnet
			s.append(_box(Vector3(-0.47, 0.52, -1.72), Vector3(0.47, 1.0, -1.64), CAMO_A)) # grille panel
			for gx in [-0.24, -0.16, -0.08, 0.0, 0.08, 0.16, 0.24]:
				s.append(_box(Vector3(gx - 0.025, 0.6, -1.74), Vector3(gx + 0.025, 0.92, -1.68), DARK))
			for sx in [-1.0, 1.0]:
				s.append(_sph(Vector3(0.35 * sx, 0.86, -1.72), 0.07, LIGHT))
				var xa := 0.45 if sx > 0 else -0.8
				s.append(_box(Vector3(xa, 0.86, -1.68), Vector3(xa + 0.35, 0.93, -0.5), CAMO_A)) # flat wing
				s.append(_box(Vector3(xa + (0.21 if sx > 0 else 0.0), 0.86, 0.62), Vector3(xa + (0.35 if sx > 0 else 0.14), 0.96, 1.38), CAMO_A)) # rear arch
			# windscreen frame + glass
			s.append(_box(Vector3(-0.7, 1.0, -0.56), Vector3(0.7, 1.5, -0.48), CAMO_A))
			s.append(_box(Vector3(-0.62, 1.06, -0.58), Vector3(-0.03, 1.44, -0.46), GLASS))
			s.append(_box(Vector3(0.03, 1.06, -0.58), Vector3(0.62, 1.44, -0.46), GLASS))
			# seats, steering wheel, spare
			for sx in [-1.0, 1.0]:
				s.append(_box(Vector3(0.12 * sx if sx > 0 else -0.52, 0.62, -0.25), Vector3(0.52 if sx > 0 else -0.12, 0.8, 0.15), CAMO_B))
				s.append(_box(Vector3(0.12 * sx if sx > 0 else -0.52, 0.8, 0.1), Vector3(0.52 if sx > 0 else -0.12, 1.12, 0.2), CAMO_B))
			s.append(_box(Vector3(-0.5, 0.62, 0.95), Vector3(0.5, 0.82, 1.45), CAMO_B))
			s.append(_cyl(2, Vector3(-0.32, 1.02, -0.3), 0.17, 0.02, DARK))
			s.append(_cyl(2, Vector3(0, 0.8, 1.72), 0.34, 0.1, WHEEL))
		"aa":
			# twin 23 mm cannon (ZU style) in a dug-in pit with a trench
			# running back from it
			_pit(s, Vector3.ZERO, 2.9, 4.2, 0.95)
			s.append(_box(Vector3(-0.6, -0.2, 3.0), Vector3(0.6, 1.2, 4.5), AIR)) # pit entrance
			_trench(s, Vector3(0, 0, 3.2), Vector3(1.6, 0, 7.6), 1.0)
			s.append(_box(Vector3(-0.75, 0.0, 2.8), Vector3(0.75, 0.15, 4.3), EARTH))
			# carriage on the ground, wheels folded to the sides, ammo crates
			s.append(_box(Vector3(-1.25, 0.1, -1.1), Vector3(1.25, 0.32, 1.3), CAMO_B, BODY, [Vector4(0.7, 0, 1, 1.9), Vector4(-0.7, 0, 1, 1.9)]))
			for sx in [-1.0, 1.0]:
				s.append(_cyl(0, Vector3(1.45 * sx, 0.45, 0.3), 0.42, 0.11, WHEEL))
				s.append(_cyl(0, Vector3(1.57 * sx, 0.45, 0.3), 0.16, 0.03, CAMO_B))
				s.append(_box(Vector3(2.0 * sx - 0.35, 0.1, -1.6), Vector3(2.0 * sx + 0.35, 0.5, -0.9), WOOD))
			s.append(_cyl(1, Vector3(0, 0.6, 0.1), 0.38, 0.3, CAMO_B)) # pedestal
			# upper mount (traverses): seats, sight, ammo boxes
			s.append(_box(Vector3(-0.55, 0.85, -0.45), Vector3(0.55, 1.3, 0.7), CAMO_A, TURRET))
			s.append(_box(Vector3(-1.0, 0.85, 0.35), Vector3(-0.55, 1.05, 0.85), DARK, TURRET)) # seats
			s.append(_box(Vector3(0.55, 0.85, 0.35), Vector3(1.0, 1.05, 0.85), DARK, TURRET))
			s.append(_box(Vector3(-0.1, 1.3, 0.35), Vector3(0.1, 1.75, 0.55), STEEL, TURRET)) # sight post
			# twin barrels with ammo boxes (elevate)
			s.append(_box(Vector3(-0.55, 1.05, -0.5), Vector3(-0.25, 1.4, 0.6), CAMO_A, GUN))
			s.append(_box(Vector3(0.25, 1.05, -0.5), Vector3(0.55, 1.4, 0.6), CAMO_A, GUN))
			s.append(_box(Vector3(-0.22, 1.08, -0.6), Vector3(0.22, 1.32, 0.7), CAMO_B, GUN)) # receivers
			for bx in [-0.14, 0.14]:
				s.append(_seg(Vector3(bx, 1.2, -0.55), Vector3(bx, 1.2, -2.9), 0.045, STEEL, GUN))
				s.append(_cyl(2, Vector3(bx, 1.2, -2.85), 0.075, 0.12, STEEL, GUN))
		"pillbox":
			# concrete pillbox half dug in: earth bank, chamfered roof under
			# snow, machine-gun slits on the front and the sides
			s.append(_box(Vector3(-3.5, 0.0, -2.9), Vector3(3.5, 0.95, 2.9), EARTH, BODY, [Vector4(1, 1.15, 0, 3.5), Vector4(-1, 1.15, 0, 3.5), Vector4(0, 1.15, 1, 2.9), Vector4(0, 1.15, -1, 2.9)]))
			s.append(_box(Vector3(-3.5, 0.55, -2.9), Vector3(3.5, 0.98, 2.9), SNOW, BODY, [Vector4(1, 1.15, 0, 3.45), Vector4(-1, 1.15, 0, 3.45), Vector4(0, 1.15, 1, 2.85), Vector4(0, 1.15, -1, 2.85)]))
			s.append(_box(Vector3(-2.6, 0.0, -2.0), Vector3(2.6, 1.95, 2.0), CONCRETE, BODY, [Vector4(1, 1, 0, 4.05), Vector4(-1, 1, 0, 4.05), Vector4(0, 1, 1, 3.45), Vector4(0, 1, -1, 3.45)]))
			s.append(_box(Vector3(-2.3, 1.88, -1.7), Vector3(2.3, 2.02, 1.7), SNOW, BODY, [Vector4(1, 1, 0, 4.05), Vector4(-1, 1, 0, 4.05), Vector4(0, 1, 1, 3.45), Vector4(0, 1, -1, 3.45)]))
			for ex in [-1.15, 1.15]:
				s.append(_box(Vector3(ex - 0.5, 1.05, -2.1), Vector3(ex + 0.5, 1.32, -1.75), DARK)) # front slits
				s.append(_seg(Vector3(ex, 1.18, -1.9), Vector3(ex, 1.18, -2.45), 0.05, STEEL))
			for sx in [-1.0, 1.0]:
				s.append(_box(Vector3(2.45 * sx - 0.2, 1.05, -0.9), Vector3(2.45 * sx + 0.2, 1.3, 0.1), DARK)) # side slits
			s.append(_box(Vector3(-0.45, 0.0, 1.8), Vector3(0.45, 1.3, 2.1), DARK)) # door
			s.append(_box(Vector3(-0.55, 0.0, 2.0), Vector3(0.55, 1.2, 3.0), AIR)) # door cut through the bank
			s.append(_box(Vector3(-0.55, 0.0, 2.0), Vector3(0.55, 0.06, 3.0), EARTH))
		"howitzer":
			# 152 mm gun-howitzer: big tyres, long barrel with a muzzle
			# brake, small shield, long split trail with spades
			for sx in [-1.0, 1.0]:
				s.append(_cyl(0, Vector3(1.1 * sx, 0.62, 0.3), 0.62, 0.15, WHEEL))
				s.append(_cyl(0, Vector3(1.27 * sx, 0.62, 0.3), 0.3, 0.04, CAMO_B))
				s.append(_cyl(0, Vector3(1.31 * sx, 0.62, 0.3), 0.1, 0.03, STEEL))
				s.append(_seg(Vector3(0.3 * sx, 0.6, 0.7), Vector3(1.25 * sx, 0.2, 4.6), 0.12, CAMO_A))
				s.append(_box(Vector3(1.25 * sx - 0.2, 0.0, 4.45), Vector3(1.25 * sx + 0.2, 0.25, 4.75), DARK)) # spade
			s.append(_cyl(0, Vector3(0, 0.62, 0.3), 0.1, 1.0, STEEL)) # axle
			s.append(_box(Vector3(-0.4, 0.55, -0.3), Vector3(0.4, 1.05, 0.9), CAMO_A)) # lower carriage
			s.append(_box(Vector3(-0.95, 0.7, -0.5), Vector3(0.95, 1.55, -0.38), CAMO_A, BODY, [Vector4(0.6, 1, 0, 1.95), Vector4(-0.6, 1, 0, 1.95)])) # shield
			s.append(_box(Vector3(-0.25, 0.95, -0.55), Vector3(0.25, 1.35, -0.33), AIR))
			s.append(_box(Vector3(-0.32, 0.92, -0.7), Vector3(0.32, 1.38, 1.3), CAMO_B, GUN)) # cradle + breech
			s.append(_seg(Vector3(0, 1.15, -0.6), Vector3(0, 1.15, -2.0), 0.15, STEEL, GUN))
			s.append(_seg(Vector3(0, 1.15, -2.0), Vector3(0, 1.15, -4.65), 0.11, STEEL, GUN))
			s.append(_seg(Vector3(0, 1.4, -0.4), Vector3(0, 1.4, -1.7), 0.09, CAMO_B, GUN)) # recuperator
			s.append(_box(Vector3(-0.19, 0.96, -5.05), Vector3(0.19, 1.34, -4.6), STEEL, GUN)) # muzzle brake
			s.append(_box(Vector3(-0.25, 1.06, -4.95), Vector3(0.25, 1.24, -4.85), AIR, GUN))
			s.append(_box(Vector3(-0.25, 1.06, -4.78), Vector3(0.25, 1.24, -4.68), AIR, GUN))
		"house":
			# log house: dark timber walls, gabled roof under deep snow,
			# brick chimney, small framed windows
			s.append(_box(Vector3(-2.8, 0, -3.6), Vector3(2.8, 2.5, 3.6), WOOD))
			for sx in [-1.0, 1.0]:
				for z in [-2.1, 0.0, 2.1]:
					s.append(_box(Vector3(2.72 * sx - 0.12, 0.95, z - 0.5), Vector3(2.72 * sx + 0.12, 1.75, z + 0.5), CANVAS))
					s.append(_box(Vector3(2.75 * sx - 0.12, 1.05, z - 0.36), Vector3(2.75 * sx + 0.12, 1.65, z + 0.36), GLASS))
			for z in [-3.62, 3.62]:
				for x in [-1.2, 1.2]:
					s.append(_box(Vector3(x - 0.5, 0.95, z - 0.12), Vector3(x + 0.5, 1.75, z + 0.12), CANVAS))
					s.append(_box(Vector3(x - 0.36, 1.05, z - 0.14), Vector3(x + 0.36, 1.65, z + 0.14), GLASS))
			s.append(_box(Vector3(-3.25, 2.35, -3.8), Vector3(3.25, 4.9, 3.8), DARK, BODY, [Vector4(0.72, 1, 0, 4.75), Vector4(-0.72, 1, 0, 4.75)]))
			s.append(_box(Vector3(-3.3, 2.5, -3.85), Vector3(3.3, 5.0, 3.85), SNOW, BODY, [Vector4(0.72, 1, 0, 4.88), Vector4(-0.72, 1, 0, 4.88)]))
			s.append(_box(Vector3(-2.8, 2.45, -3.66), Vector3(2.8, 4.6, 3.66), WOOD, BODY, [Vector4(0.72, 1, 0, 4.55), Vector4(-0.72, 1, 0, 4.55)])) # gables
			s.append(_box(Vector3(0.7, 3.4, 0.8), Vector3(1.25, 5.4, 1.35), CONCRETE))
			s.append(_box(Vector3(0.65, 5.4, 0.75), Vector3(1.3, 5.52, 1.4), SNOW))
			s.append(_box(Vector3(-0.45, 0.0, 3.55), Vector3(0.45, 1.9, 3.75), DARK)) # door
		"barn":
			s.append(_box(Vector3(-3.5, 0, -6.5), Vector3(3.5, 3.0, 6.5), WOOD))
			s.append(_box(Vector3(-4.0, 2.8, -6.8), Vector3(4.0, 5.4, 6.8), DARK, BODY, [Vector4(0.55, 1, 0, 5.15), Vector4(-0.55, 1, 0, 5.15)]))
			s.append(_box(Vector3(-4.05, 2.95, -6.85), Vector3(4.05, 5.5, 6.85), SNOW, BODY, [Vector4(0.55, 1, 0, 5.27), Vector4(-0.55, 1, 0, 5.27)]))
			s.append(_box(Vector3(-3.5, 2.9, -6.55), Vector3(3.5, 5.0, 6.55), WOOD, BODY, [Vector4(0.55, 1, 0, 4.95), Vector4(-0.55, 1, 0, 4.95)]))
			s.append(_box(Vector3(-1.5, 0.0, -6.62), Vector3(1.5, 2.7, -6.45), DARK)) # big doors
			s.append(_box(Vector3(-0.06, 0.0, -6.66), Vector3(0.06, 2.7, -6.45), WOOD))
			for z in [-3.0, 0.0, 3.0]:
				s.append(_box(Vector3(-3.62, 0.0, z - 0.1), Vector3(3.62, 3.0, z + 0.1), DARK)) # posts
		"church":
			# village church: whitewashed nave and bell tower, dark roofs,
			# an onion dome with a spire
			s.append(_box(Vector3(-3.0, 0, -1.8), Vector3(3.0, 4.6, 7.2), CONCRETE))
			s.append(_box(Vector3(-3.4, 4.4, -1.9), Vector3(3.4, 7.6, 7.5), DARK, BODY, [Vector4(0.95, 1, 0, 7.5), Vector4(-0.95, 1, 0, 7.5)]))
			s.append(_box(Vector3(-3.45, 4.55, -1.95), Vector3(3.45, 7.7, 7.55), SNOW, BODY, [Vector4(0.95, 1, 0, 7.62), Vector4(-0.95, 1, 0, 7.62)]))
			for z in [0.5, 2.7, 4.9]:
				for sx in [-1.0, 1.0]:
					s.append(_box(Vector3(3.0 * sx - 0.12, 1.6, z - 0.3), Vector3(3.0 * sx + 0.12, 3.4, z + 0.3), GLASS))
			s.append(_box(Vector3(-1.8, 0, -5.2), Vector3(1.8, 9.6, -1.6), CONCRETE)) # tower
			s.append(_box(Vector3(-0.35, 7.6, -5.25), Vector3(0.35, 8.8, -5.1), DARK)) # belfry openings
			s.append(_box(Vector3(-1.85, 7.6, -3.75), Vector3(-1.7, 8.8, -3.05), DARK))
			s.append(_box(Vector3(1.7, 7.6, -3.75), Vector3(1.85, 8.8, -3.05), DARK))
			s.append(_box(Vector3(-2.0, 9.5, -5.4), Vector3(2.0, 10.4, -1.4), DARK, BODY, [Vector4(1, 0.9, 0, 10.9), Vector4(-1, 0.9, 0, 10.9), Vector4(0, 0.9, 1, 7.48), Vector4(0, 0.9, -1, 12.28)]))
			s.append(_cyl(1, Vector3(0, 10.7, -3.4), 0.55, 0.45, CONCRETE)) # drum
			s.append(_sph(Vector3(0, 11.9, -3.4), 1.05, DARK)) # onion dome
			s.append(_seg(Vector3(0, 12.7, -3.4), Vector3(0, 13.4, -3.4), 0.28, DARK))
			s.append(_seg(Vector3(0, 13.4, -3.4), Vector3(0, 14.6, -3.4), 0.07, STEEL)) # spire
			s.append(_box(Vector3(-0.6, 0, -5.3), Vector3(0.6, 2.4, -5.15), DARK)) # door
		"ruin":
			# burnt-out house: broken log walls, no roof, the stove chimney
			# still standing, charred beams, snow inside
			s.append(_box(Vector3(-2.8, 0, -3.6), Vector3(2.8, 2.5, 3.6), WOOD))
			s.append(_box(Vector3(-2.55, 0.12, -3.35), Vector3(2.55, 3.0, 3.35), AIR))
			s.append(_box(Vector3(-3.0, 0.9, -4.0), Vector3(3.0, 3.0, 0.5), AIR, BODY, [Vector4(-0.45, 1, 0.25, 1.2)]))
			s.append(_box(Vector3(-3.0, 1.4, 1.0), Vector3(3.0, 3.0, 4.0), AIR, BODY, [Vector4(0.5, 1, -0.3, 1.5)]))
			s.append(_box(Vector3(-2.55, 0.0, -3.35), Vector3(2.55, 0.25, 3.35), SNOW))
			s.append(_box(Vector3(0.3, 0.0, 0.4), Vector3(1.15, 4.3, 1.25), CONCRETE)) # stove chimney
			s.append(_box(Vector3(-0.4, 0.0, -0.2), Vector3(1.4, 1.3, 1.5), CONCRETE)) # stove
			s.append(_seg(Vector3(-2.2, 0.3, -2.5), Vector3(1.8, 1.9, 2.6), 0.14, DARK)) # fallen beams
			s.append(_seg(Vector3(2.4, 0.25, -1.5), Vector3(-1.2, 0.4, 3.0), 0.13, DARK))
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


var _kernel: Array[Vector3i] = []


func _mesh_part(p: int) -> Array:
	if _kernel.is_empty():
		# offsets within ~2.3 voxels: the volume's gradient = smooth normal
		# (sloped plates shade evenly instead of as stairs)
		for dz in range(-2, 3):
			for dy in range(-2, 3):
				for dx in range(-2, 3):
					var l := Vector3(dx, dy, dz).length()
					if l > 0.0 and l <= 2.3:
						_kernel.append(Vector3i(dx, dy, dz))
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
				var sm := Vector3.ZERO
				var g := Vector3.ZERO
				for o: Vector3i in _kernel:
					if _occ_part(i + o.x, j + o.y, k + o.z, p):
						g += Vector3(o)
				if g.length() > 0.5:
					sm = -g.normalized()
				for di in 6:
					var d: Vector3i = DIRS[di]
					if _occ_part(i + d.x, j + d.y, k + d.z, p):
						continue
					var fn := Vector3(d)
					var n := sm if sm != Vector3.ZERO and sm.dot(fn) > -0.2 else fn
					_face(i, j, k, d, di, m, shd, n, verts, norms, cols, uvs)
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


func _face(i: int, j: int, k: int, d: Vector3i, di: int, m: int, shd: float, n: Vector3,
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
	for o in order:
		verts.append(corners[o])
		norms.append(n)
		cols.append(Color(shd, shd, shd, ao[o]))
		uvs.append(Vector2(di, m))
