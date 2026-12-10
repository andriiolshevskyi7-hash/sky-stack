class_name VoxelPlane
## The propeller planes as real voxel models, shaped from the three-view
## drawings of WWII German and Soviet types but NEUTRAL: no insignia, no
## numbers or lettering, grey camouflage only. Five types:
##   bf109 - Bf 109 G-6 fighter           fw190 - Fw 190 A-8 fighter (radial)
##   yak9  - Yak-9 fighter                il2   - Il-2M3 attacker: 8 rockets on
##   pe8   - Pe-8 four-engine heavy bomber        rails, 2 bombs, rear gunner
## Painted voxel by voxel (camouflage, panel lines, rivets, soot, wear) and
## meshed into cube faces with smooth normals taken from the voxel volume
## (curved panels shade smoothly, the silhouette stays voxel-crisp) and
## per-vertex voxel AO. Six parts: the airframe, ailerons, elevators, rudder
## (on their hinge lines, VoxelModel moves them) and the canopy glass. The
## voxel size scales with the plane (3.5 cm on a fighter, 9 cm on the
## bomber), so every type shows the same detail on screen; a coarse set (2x)
## is drawn far away. Prebuilt into assets/planes by tools/build_voxels.gd.
##
## Vertex data: COLOR.rgb = shade (panel lines, soot, wear), COLOR.a = AO,
## UV.x = face direction index, UV.y = material id.

const VERSION := 12
## Defaults (fighters): wing dihedral bent into the mesh outboard of BEND_X.
const DIHEDRAL := 0.105
const BEND_X := 0.55
## Fighter voxel size (fine / far).
const V := 0.035
const V_LO := 0.07
## Metres -> game units (a 9.3 m fighter is 40 units long, Jet).
const LENGTH := 9.3
const GAME_LEN := 40.0
const SCALE := GAME_LEN / LENGTH

## Materials (VoxelModel palettes). ACCENT = weapons steel, INS_OUT = bomb
## body, INS_IN = rocket warheads (the old insignia slots).
enum { CAMO_A, CAMO_B, UNDER, ACCENT, GLASS, FRAME, EXHAUST, SPINNER, INS_OUT, INS_IN, SPIN_TIP, DARK, PILOT, NAV_R, NAV_G, BAND }
enum { BODY, AIL_L, AIL_R, ELEV, RUDDER, CANOPY }
const PARTS := 6
const KINDS := ["bf109", "fw190", "yak9", "il2", "pe8"]
const FIGHTERS := ["bf109", "fw190", "yak9"]

## Per type (metres, plane space: x right, y up, -z forward):
## grid [width, height, length] + bottom gy; v voxel size; len real length;
## scheme: each type its own grey / black camouflage - "splinter" (Bf 109),
## "squiggle" (Fw 190: black wavy lines on grey), "bands" (Yak-9: broad
## diagonal bands), "dapple" (Il-2: big black blotches), "night" (Pe-8:
## grey upper, black sides and undersides); nose_paint: a dark nose up to z;
## fus stations [z, half width, half height, centre y]; canopy [z, height];
## wing / stab / fin: span, leading edge z and chord at root and tip, tip
## rounding, height, thickness, hinge; props [x, y, z, radius] (x mirrored
## when > 0); optional: radial, bulges, radiators, belly, exhaust, gunner_z,
## glass_nose (z where the glazing ends), domes [z, r, top?], nacelles
## [x, y, z0, z1, r, prop?], stores [type, x, y, z, length, r].
const CFG := {
	"bf109": {
		"grid": [10.5, 3.15, 9.52], "gy": -1.1, "v": 0.035, "len": 9.0, "scheme": "splinter", "bend_x": 0.55, "dihedral": 0.105,
		"nose": -4.55, "spin": -3.93, "spin_r": 0.385, "spin_k": 0.55, "spin_y": 0.1, "tail": 4.4,
		"fus": [[-3.93, 0.4, 0.41, 0.09], [-3.55, 0.46, 0.49, 0.07], [-2.95, 0.47, 0.535, 0.085], [-2.15, 0.47, 0.58, 0.1],
			[-1.9, 0.46, 0.6, 0.1], [-1.35, 0.44, 0.59, 0.07], [-0.65, 0.42, 0.585, 0.065], [0.05, 0.37, 0.525, 0.105],
			[0.95, 0.31, 0.45, 0.17], [1.95, 0.24, 0.37, 0.25], [2.95, 0.17, 0.3, 0.34], [3.75, 0.11, 0.24, 0.43],
			[4.25, 0.05, 0.14, 0.46], [4.4, 0.01, 0.02, 0.42]],
		"canopy": [[-1.95, 0.0], [-1.8, 0.17], [-1.58, 0.3], [-1.05, 0.32], [-0.75, 0.29], [-0.6, 0.1], [-0.55, 0.0]],
		"canopy_flat": true, "frames": [-1.92, -1.57, -0.97, -0.6], "head_z": -1.12,
		"panels": [-3.91, -3.17, -2.13, -1.91, -0.57, 0.07, 0.81, 1.55, 2.31, 3.01, 3.67],
		"exhaust": [-3.65, -2.87, 0.12], "bulges": true, "radiators": true,
		"wing": {"semi": 4.96, "le0": -2.1, "le1": -1.93, "c0": 1.97, "c1": 0.98, "round": 0.86, "y": -0.38, "t0": 0.28, "t1": 0.11,
			"ail": [0.56, 0.86, 0.72]},
		"stab": {"semi": 1.52, "le0": 3.05, "le1": 3.31, "c0": 0.98, "c1": 0.58, "round": 0.72, "y": 0.66, "t": 0.09, "hinge": 0.6},
		"fin": {"le0": 2.97, "le1": 3.4, "c0": 1.2, "c1": 0.62, "h": 1.0, "y": 0.6, "round": 0.62, "t": 0.07, "hinge": 0.56},
		"props": [[0.0, 0.1, -4.05, 1.5]],
	},
	"fw190": {
		"grid": [11.0, 3.4, 9.2], "gy": -1.15, "v": 0.035, "len": 9.0, "scheme": "squiggle", "nose_paint": -2.75, "bend_x": 0.6, "dihedral": 0.1,
		"nose": -4.35, "spin": -3.86, "spin_r": 0.42, "spin_k": 0.38, "spin_y": 0.05, "tail": 4.25, "radial": true,
		"fus": [[-3.86, 0.6, 0.61, 0.05], [-3.45, 0.64, 0.66, 0.05], [-2.65, 0.6, 0.64, 0.06], [-1.95, 0.5, 0.62, 0.08],
			[-1.2, 0.45, 0.6, 0.08], [-0.4, 0.41, 0.56, 0.09], [0.5, 0.34, 0.48, 0.14], [1.5, 0.26, 0.4, 0.2],
			[2.5, 0.18, 0.32, 0.28], [3.4, 0.11, 0.25, 0.36], [4.0, 0.05, 0.16, 0.42], [4.25, 0.01, 0.03, 0.42]],
		"canopy": [[-1.9, 0.0], [-1.75, 0.18], [-1.5, 0.3], [-0.95, 0.36], [-0.4, 0.34], [0.05, 0.22], [0.45, 0.0]],
		"frames": [-1.88, -1.5], "head_z": -1.0,
		"panels": [-3.84, -3.2, -2.4, -1.9, 0.5, 1.25, 2.05, 2.9, 3.6],
		"exhaust": [-2.75, -2.25, -0.08],
		"wing": {"semi": 5.25, "le0": -1.95, "le1": -1.45, "c0": 2.25, "c1": 1.05, "round": 0.9, "y": -0.42, "t0": 0.32, "t1": 0.11,
			"ail": [0.55, 0.9, 0.75]},
		"stab": {"semi": 1.85, "le0": 3.05, "le1": 3.3, "c0": 1.05, "c1": 0.62, "round": 0.65, "y": 0.42, "t": 0.09, "hinge": 0.58},
		"fin": {"le0": 2.85, "le1": 3.45, "c0": 1.35, "c1": 0.6, "h": 1.05, "y": 0.48, "round": 0.6, "t": 0.07, "hinge": 0.55},
		"props": [[0.0, 0.05, -3.95, 1.65]],
	},
	"yak9": {
		"grid": [10.5, 3.15, 9.52], "gy": -1.1, "v": 0.035, "len": 8.55, "scheme": "bands", "bend_x": 0.55, "dihedral": 0.105,
		"nose": -4.4, "spin": -3.8, "spin_r": 0.36, "spin_k": 0.8, "spin_y": 0.1, "tail": 4.15,
		"fus": [[-3.8, 0.36, 0.37, 0.09], [-3.2, 0.42, 0.45, 0.07], [-2.4, 0.44, 0.48, 0.08], [-1.8, 0.45, 0.52, 0.08],
			[-1.1, 0.44, 0.55, 0.07], [-0.4, 0.4, 0.54, 0.06], [0.4, 0.34, 0.47, 0.14], [1.4, 0.26, 0.38, 0.22],
			[2.4, 0.19, 0.295, 0.305], [3.3, 0.12, 0.22, 0.38], [3.9, 0.06, 0.14, 0.42], [4.15, 0.01, 0.02, 0.38]],
		"canopy": [[-1.65, 0.0], [-1.5, 0.2], [-1.3, 0.36], [-0.7, 0.38], [-0.4, 0.3], [-0.25, 0.0]],
		"frames": [-1.63, -1.3, -0.7], "head_z": -0.95,
		"panels": [-3.78, -2.9, -2.1, -1.63, -0.3, 0.5, 1.5, 2.5, 3.3],
		"exhaust": [-3.5, -2.5, 0.2], "belly": true,
		"wing": {"semi": 4.87, "le0": -2.1, "le1": -1.62, "c0": 2.3, "c1": 0.95, "round": 0.84, "y": -0.36, "t0": 0.3, "t1": 0.1,
			"ail": [0.5, 0.84, 0.74]},
		"stab": {"semi": 1.6, "le0": 2.85, "le1": 3.08, "c0": 1.0, "c1": 0.6, "round": 0.6, "y": 0.38, "t": 0.09, "hinge": 0.6},
		"fin": {"le0": 2.75, "le1": 3.35, "c0": 1.32, "c1": 0.55, "h": 1.15, "y": 0.55, "round": 0.5, "t": 0.07, "hinge": 0.55},
		"props": [[0.0, 0.1, -3.92, 1.5]],
	},
	"il2": {
		"grid": [15.0, 4.0, 12.2], "gy": -1.45, "v": 0.045, "len": 11.6, "scheme": "dapple", "nose_paint": -3.3, "bend_x": 1.85, "dihedral": 0.12,
		"nose": -5.75, "spin": -5.25, "spin_r": 0.37, "spin_k": 0.7, "spin_y": 0.05, "tail": 5.75,
		"fus": [[-5.25, 0.38, 0.42, 0.05], [-4.6, 0.46, 0.55, 0.0], [-3.6, 0.52, 0.66, 0.0], [-2.6, 0.55, 0.72, 0.02],
			[-1.8, 0.55, 0.74, 0.04], [-0.8, 0.53, 0.72, 0.06], [0.2, 0.48, 0.66, 0.1], [1.4, 0.38, 0.55, 0.18],
			[2.8, 0.27, 0.43, 0.28], [4.2, 0.17, 0.32, 0.38], [5.3, 0.08, 0.2, 0.44], [5.75, 0.01, 0.03, 0.44]],
		"canopy": [[-2.55, 0.0], [-2.4, 0.22], [-2.1, 0.36], [-1.0, 0.38], [-0.2, 0.36], [0.25, 0.3], [0.5, 0.0]],
		"canopy_flat": true, "frames": [-2.52, -2.1, -1.55, -1.0, -0.38], "head_z": -1.75, "gunner_z": -0.1,
		"panels": [-5.2, -4.3, -3.3, -2.55, 0.55, 1.6, 2.8, 4.0, 5.0],
		"exhaust": [-4.9, -3.9, 0.05],
		"wing": {"semi": 7.3, "le0": -2.1, "le1": -0.9, "c0": 2.95, "c1": 1.05, "round": 0.92, "y": -0.55, "t0": 0.62, "t1": 0.15,
			"ail": [0.55, 0.92, 0.74]},
		"stab": {"semi": 2.3, "le0": 4.2, "le1": 4.5, "c0": 1.35, "c1": 0.75, "round": 0.65, "y": 0.38, "t": 0.12, "hinge": 0.58},
		"fin": {"le0": 3.95, "le1": 4.65, "c0": 1.75, "c1": 0.75, "h": 1.3, "y": 0.55, "round": 0.55, "t": 0.09, "hinge": 0.55},
		"props": [[0.0, 0.05, -5.38, 1.8]],
		# undercarriage fairings under the centre section
		"nacelles": [[1.55, -0.74, -2.5, 0.1, 0.24, false]],
		# 4 x RS-82 rockets on rails under each outer wing, 2 x FAB-100
		"stores": [["r", 2.6, -0.84, -1.75, 0.86, 0.05], ["r", 2.95, -0.84, -1.7, 0.86, 0.05], ["r", 3.3, -0.84, -1.65, 0.86, 0.05],
			["r", 3.65, -0.84, -1.6, 0.86, 0.05], ["b", 0.9, -0.9, -1.45, 0.96, 0.14]],
	},
	"pe8": {
		"grid": [40.0, 7.6, 24.6], "gy": -2.6, "v": 0.09, "len": 23.6, "scheme": "night", "bend_x": 1.3, "dihedral": 0.07,
		"nose": -11.8, "spin": -11.8, "spin_r": 0.0, "spin_k": 1.0, "spin_y": 0.0, "tail": 11.8, "glass_nose": -9.7,
		"fus": [[-11.8, 0.25, 0.3, -0.1], [-11.4, 0.75, 0.8, -0.05], [-10.6, 1.05, 1.15, 0.0], [-9.4, 1.2, 1.35, 0.05],
			[-8.0, 1.25, 1.45, 0.1], [-5.0, 1.25, 1.45, 0.1], [-1.0, 1.2, 1.4, 0.1], [3.0, 1.0, 1.2, 0.2],
			[6.5, 0.75, 0.95, 0.35], [9.5, 0.5, 0.7, 0.55], [11.4, 0.3, 0.45, 0.7], [11.8, 0.22, 0.35, 0.72]],
		"canopy": [[-8.7, 0.0], [-8.35, 0.3], [-7.9, 0.5], [-6.6, 0.55], [-6.0, 0.45], [-5.6, 0.0]],
		"canopy_flat": true, "frames": [-8.6, -8.0, -7.4, -6.8, -6.2], "head_z": -7.6,
		"panels": [-9.7, -8.7, -5.5, -3.0, 0.0, 3.0, 6.0, 9.0],
		"domes": [[-1.5, 0.62, true], [11.55, 0.48, false]],
		"wing": {"semi": 19.55, "le0": -4.4, "le1": -1.4, "c0": 6.3, "c1": 2.5, "round": 0.93, "y": -0.3, "t0": 1.55, "t1": 0.4,
			"ail": [0.6, 0.93, 0.74]},
		"stab": {"semi": 5.6, "le0": 8.6, "le1": 9.6, "c0": 3.0, "c1": 1.6, "round": 0.6, "y": 0.6, "t": 0.28, "hinge": 0.6},
		"fin": {"le0": 8.1, "le1": 10.0, "c0": 3.8, "c1": 1.7, "h": 3.6, "y": 0.9, "round": 0.5, "t": 0.22, "hinge": 0.58},
		"nacelles": [[5.1, -0.25, -6.3, 1.2, 0.68, true], [10.4, -0.25, -5.4, 1.0, 0.62, true]],
		"props": [[5.1, -0.25, -6.75, 1.8], [10.4, -0.25, -5.85, 1.8]],
	},
}

## Hinge lines per type (plane space, metres): {part: [point, axis]}.
static var hinges := {}

static var _meshes := {}
static var _task := {}
static var _arrays := {}

var kind := "bf109"
var cfg: Dictionary
var vs := V
var nx := 300
var ny := 90
var nz := 272
var gy := -1.1
var grid := PackedByteArray()
var part := PackedByteArray()
var shade := PackedFloat32Array()
var _ck := 1.0 # camouflage pattern scale (bigger planes, bigger patches)


## Set the type and voxel size (lo = the coarse far-away set).
func setup(k: String, lo := false) -> VoxelPlane:
	kind = k
	cfg = CFG[k]
	vs = float(cfg["v"]) * (2.0 if lo else 1.0)
	var g: Array = cfg["grid"]
	nx = int(round(float(g[0]) / vs))
	ny = int(round(float(g[1]) / vs))
	nz = int(round(float(g[2]) / vs))
	gy = cfg["gy"]
	_ck = maxf(1.0, float(cfg["len"]) / 9.0)
	return self


static func _cache_path(k: String) -> String:
	return "user://cache/voxel_%s_v%d_%d.res" % [k, VERSION, PARTS]


## Real length of a type in metres (VoxelModel LOD distance).
static func length_of(k: String) -> float:
	return float(CFG[k]["len"])


## Which type a plane flies: attackers the Il-2; heavy fighters the Fw 190
## (Luftwaffe side); everything else the Bf 109 (team 0) or the Yak-9.
static func kind_for(team: int, plane: int) -> String:
	var branch := -1
	if plane >= 0 and plane < Planes.LIST.size():
		branch = int(Planes.LIST[plane]["branch"])
	if branch == Planes.ATTACK:
		return "il2"
	if team == 1:
		return "yak9"
	return "fw190" if branch == Planes.HEAVY else "bf109"


static func kind_for_team(team: int) -> String:
	return "yak9" if team == 1 else "bf109"


static func _load_pack(path: String) -> Array:
	if not ResourceLoader.exists(path):
		return []
	var m := load(path) as ArrayMesh
	if m == null or m.get_surface_count() != PARTS or int(m.get_meta("version", 0)) != VERSION:
		return []
	var list: Array = []
	for i in PARTS:
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, m.surface_get_arrays(i))
		list.append(am)
	return list


## Load a type's meshes; true once they are ready. The fine and coarse sets
## ship with the game (tools/build_voxels.gd); without them the coarse set
## is voxelised on a worker thread the first time and cached.
static func prepare(k: String = "bf109") -> bool:
	if not hinges.has(k):
		hinges[k] = _define_hinges(k)
	if not _meshes.has(k + "_hi"):
		var fl := _load_pack("res://assets/planes/voxel_%s.res" % k)
		if not fl.is_empty():
			_meshes[k + "_hi"] = fl
	return prepare_lo(k)


## The coarse (far) meshes of a type.
static func prepare_lo(k: String) -> bool:
	if _meshes.has(k):
		return true
	if not _task.has(k):
		var sl := _load_pack("res://assets/planes/voxel_%s_lo.res" % k)
		if sl.is_empty():
			sl = _load_pack(_cache_path(k))
		if not sl.is_empty():
			_meshes[k] = sl
			return true
		_task[k] = WorkerThreadPool.add_task(_build_arrays.bind(k))
		return false
	if not WorkerThreadPool.is_task_completed(_task[k]):
		return false
	WorkerThreadPool.wait_for_task_completion(_task[k])
	var pack := ArrayMesh.new()
	var list2: Array = []
	for i in PARTS:
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _arrays[k][i])
		list2.append(am)
		pack.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _arrays[k][i])
	pack.set_meta("version", VERSION)
	_arrays.erase(k)
	_meshes[k] = list2
	DirAccess.make_dir_recursive_absolute("user://cache")
	ResourceSaver.save(pack, _cache_path(k))
	return true


## Build a type now and pack its parts into one mesh (tools/build_voxels.gd).
static func build_pack(k: String, lo := false) -> ArrayMesh:
	var a := VoxelPlane.new().setup(k, lo).build()
	var pack := ArrayMesh.new()
	for i in PARTS:
		pack.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a[i])
	pack.set_meta("version", VERSION)
	return pack


## Every type the winter map's fleets fly.
static func prepare_all() -> bool:
	var ok := true
	for k: String in KINDS:
		ok = prepare(k) and ok
	return ok


static func _build_arrays(k: String) -> void:
	var t0 := Time.get_ticks_msec()
	_arrays[k] = VoxelPlane.new().setup(k, true).build()
	print("VoxelPlane: %s built in %d ms" % [k, Time.get_ticks_msec() - t0])


## The part meshes (blocks until they are ready: tests, tools): the fine
## set if shipped, else the coarse one. lo = always the coarse set.
static func meshes(k: String = "bf109", lo := false) -> Array:
	while not prepare(k):
		OS.delay_msec(20)
	if not lo and _meshes.has(k + "_hi"):
		return _meshes[k + "_hi"]
	return _meshes[k]


static func _define_hinges(k: String) -> Dictionary:
	var c: Dictionary = CFG[k]
	var h := {}
	var w: Dictionary = c["wing"]
	var ail: Array = w["ail"]
	for side in [-1.0, 1.0]:
		var pts: Array[Vector3] = []
		for e: float in [ail[0], ail[1]]:
			var lc := _wing_lc(w, e)
			pts.append(bend_k(k, Vector3(e * w["semi"] * side, w["y"], lc.x + ail[2] * lc.y)))
		h[AIL_R if side > 0 else AIL_L] = [pts[0], (pts[1] - pts[0]).normalized() * side]
	var st: Dictionary = c["stab"]
	var sz: float = st["le0"] + st["hinge"] * st["c0"]
	h[ELEV] = [Vector3(0, st["y"], sz), Vector3(1, 0, 0)]
	var fn: Dictionary = c["fin"]
	var b0 := Vector3(0, fn["y"], fn["le0"] + fn["hinge"] * fn["c0"])
	var b1 := Vector3(0, fn["y"] + fn["h"], fn["le1"] + fn["hinge"] * fn["c1"])
	h[RUDDER] = [b0, (b1 - b0).normalized()]
	return h


## Mesh-space dihedral: everything outboard of the fuselage tilts up.
static func bend(p: Vector3, bx := BEND_X, dh := DIHEDRAL) -> Vector3:
	return Vector3(p.x, p.y + maxf(absf(p.x) - bx, 0.0) * dh, p.z)


static func bend_k(k: String, p: Vector3) -> Vector3:
	return bend(p, CFG[k]["bend_x"], CFG[k]["dihedral"])


## Propeller discs of a type: [position (bent), radius], mirrored.
static func props(k: String) -> Array:
	var out: Array = []
	for p: Array in CFG[k]["props"]:
		for sx in ([1.0, -1.0] if float(p[0]) > 0.0 else [1.0]):
			out.append([bend_k(k, Vector3(float(p[0]) * sx, p[1], p[2])), float(p[3])])
	return out


static func _lerp_station(st: Array, z: float) -> Vector3:
	# stations: [z, half width, half height, centre y]
	if z <= st[0][0]:
		return Vector3(st[0][1], st[0][2], st[0][3])
	for i in st.size() - 1:
		var a: Array = st[i]
		var b: Array = st[i + 1]
		if z <= b[0]:
			var t: float = (z - a[0]) / (b[0] - a[0])
			# smooth between stations
			t = t * t * (3.0 - 2.0 * t)
			return Vector3(lerpf(a[1], b[1], t), lerpf(a[2], b[2], t), lerpf(a[3], b[3], t))
	var l: Array = st[st.size() - 1]
	return Vector3(l[1], l[2], l[3])


static func _lerp_table(t: Array, z: float) -> float:
	if z <= t[0][0]:
		return t[0][1]
	for i in t.size() - 1:
		if z <= t[i + 1][0]:
			var f: float = (z - t[i][0]) / (t[i + 1][0] - t[i][0])
			f = f * f * (3.0 - 2.0 * f)
			return lerpf(t[i][1], t[i + 1][1], f)
	return t[t.size() - 1][1]


## Leading edge z and chord of a tapered surface at span fraction e, the
## tip rounded about ~45 % chord.
static func _wing_lc(w: Dictionary, e: float) -> Vector2:
	var c: float = lerpf(w["c0"], w["c1"], e)
	var le: float = lerpf(w["le0"], w["le1"], e)
	var g := clampf((e - float(w["round"])) / (1.0 - float(w["round"])), 0.0, 1.0)
	var cr := c * sqrt(maxf(1.0 - g * g, 0.0))
	return Vector2(le + (c - cr) * 0.45, cr)


static func _hash(a: int, b: int) -> float:
	var h := (a * 374761393 + b * 668265263) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	return float(h % 10000) / 10000.0


## Splinter camouflage (Luftwaffe upper surfaces): straight-edged areas.
func _splinter(x: float, z: float) -> bool:
	x /= _ck
	z /= _ck
	var q := x * 0.83 + z * 0.56
	var r := -x * 0.56 + z * 0.83
	var a := int(floor(q / 1.15 + 0.3 * floor(r / 1.6))) + int(floor(r / 1.6))
	return posmod(a, 2) == 0


## Soft blotches (side mottling, the two-grey waves).
func _blot(x: float, y: float, z: float, f: float) -> float:
	x /= _ck
	y /= _ck
	z /= _ck
	return sin(z * f * 1.0 + y * 3.3) * sin(z * f * 0.6 - y * 6.7 + 1.3) + 0.5 * sin(z * f * 1.5 + y * 9.0 + x)


## Camouflage of the upper / side / lower surfaces. region: 0 top, 1 high
## side, 2 low side, 3 under. CAMO_A / CAMO_B / UNDER / BAND are each
## type's own greys and blacks (VoxelModel palettes).
func _camo(x: float, y: float, z: float, region: int) -> int:
	var sc: String = cfg["scheme"]
	if sc == "night":
		# night bomber: grey splinter on top, black everywhere else
		if region == 0:
			return CAMO_A if _splinter(x * 0.5, z) else CAMO_B
		if region == 1:
			return CAMO_B if _blot(x, y, z, 3.0) > 0.45 else UNDER
		return UNDER
	if region >= 3:
		return UNDER
	match sc:
		"squiggle":
			# thin black wavy lines over light grey
			var m := _blot(x * 0.7, y, z + x * 0.4, 3.2)
			if region == 2:
				return CAMO_A if absf(m) < 0.12 else UNDER
			return CAMO_A if absf(m) < 0.19 else CAMO_B
		"bands":
			# broad diagonal bands of two greys, wavy edges
			var bnd := sin((z * 1.15 + x * 0.55 + y * 0.4) / _ck + 0.6 * sin(z * 2.3 / _ck + x))
			if region == 2:
				return CAMO_A if bnd > 0.55 else UNDER
			return CAMO_A if bnd > 0.1 else CAMO_B
		"dapple":
			# big black blotches over grey, a few small dark dots
			var m2 := _blot(x * 0.5, y * 0.6, z, 3.1)
			if m2 > 0.25:
				return CAMO_A
			if region == 2:
				return UNDER
			return BAND if _hash(int(floor(x / 0.35)), int(floor(z / 0.35)) + int(floor(y / 0.35)) * 7) > 0.93 else CAMO_B
	# splinter + mottled sides
	if region == 0:
		return CAMO_A if _splinter(x * 0.5, z) else CAMO_B
	if region == 1:
		var m3 := _blot(x, y, z, 7.1)
		return CAMO_A if m3 > 0.3 else (BAND if m3 < -0.5 else CAMO_B)
	var m4 := _blot(x, y, z + 3.0, 8.3)
	return CAMO_B if m4 > 0.35 else (BAND if m4 < -0.55 else UNDER)


## Material at a point (metres, plane space: x right, y up, -z forward),
## or -1 for empty; out[0] = shade, out[1] = part.
func _solid(x: float, y: float, z: float, out: Array) -> int:
	if cfg.is_empty():
		setup(kind)
	out[0] = 1.0
	out[1] = BODY
	var ax := absf(x)
	var nose: float = cfg["nose"]
	var spin: float = cfg["spin"]
	var tail: float = cfg["tail"]
	# ---- spinner
	if z >= nose and z < spin:
		var t := (z - nose) / (spin - nose)
		var r: float = cfg["spin_r"] * pow(clampf(1.0 - (1.0 - t) * (1.0 - t), 0.0, 1.0), cfg["spin_k"])
		if Vector2(x, y - float(cfg["spin_y"])).length() <= r:
			return SPIN_TIP if t < 0.1 else SPINNER
		return -1
	var f := _lerp_station(cfg["fus"], z)
	var dy := y - f.z
	var in_fus := z >= spin and z < tail and pow(ax / f.x, 2.4) + pow(absf(dy) / f.y, 2.4) <= 1.0
	var rel := dy / f.y
	# ---- gunner's machine gun (Il-2), pointing back over the tail
	var cz0: float = cfg["canopy"][0][0]
	var cz1: float = cfg["canopy"][cfg["canopy"].size() - 1][0]
	if cfg.has("gunner_z"):
		var gz: float = cfg["gunner_z"]
		var gyb := f.z + f.y * 0.9
		if ax < 0.035 and absf(y - (gyb + 0.3)) < 0.035 and z > gz + 0.1 and z < gz + 1.15:
			return DARK
	# ---- turrets (bomber): glass domes with twin guns
	if cfg.has("domes"):
		for dm: Array in cfg["domes"]:
			var dz: float = dm[0]
			var dr: float = dm[1]
			var fd := _lerp_station(cfg["fus"], dz)
			var cy: float = fd.z + fd.y * 0.86 if dm[2] else fd.z
			if absf(ax - 0.13) < 0.045 and absf(y - (cy + 0.12)) < 0.045 and z > dz and z < dz + dr + 1.0:
				return DARK
			var dd := Vector3(x, y - cy, z - dz).length()
			if dd <= dr and (not dm[2] or y >= cy - 0.05):
				if dd > dr - 0.09:
					if absf(y - cy) < 0.06 or absf(x) < 0.04:
						return FRAME
					out[1] = CANOPY
					return GLASS
				if Vector3(x, y - cy - 0.05, z - dz).length() < 0.16:
					return PILOT
				if not in_fus:
					return -1
	# ---- G-6 gun bulges on the cowling shoulders
	if cfg.has("bulges") and not in_fus and z > -3.1 and z < -2.1:
		if Vector2(ax - 0.24, dy - f.y * 0.82).length() < 0.11 * smoothstep(-3.1, -2.85, z) * (1.0 - smoothstep(-2.35, -2.1, z)) + 0.001:
			return CAMO_A
	# ---- canopy
	if z > cz0 and z < cz1:
		var hc := _lerp_table(cfg["canopy"], z)
		var ybase := f.z + f.y * 0.9
		if y >= ybase and y <= ybase + hc and hc > 0.02:
			var t2 := (y - ybase) / maxf(hc, 0.01)
			var flat: bool = cfg.get("canopy_flat", false)
			var wc := lerpf(f.x * 0.9, f.x * 0.62, t2) if flat else (f.x * 0.88) * sqrt(maxf(1.0 - t2 * t2, 0.0))
			if ax <= wc:
				var inner := ax < wc - 0.07 and y < ybase + hc - 0.07
				if inner:
					var hz: float = cfg["head_z"]
					if Vector3(x, (y - (ybase + 0.2)) * 0.9, z - hz).length() < 0.15:
						return PILOT
					if cfg.has("gunner_z") and Vector3(x, (y - (ybase + 0.2)) * 0.9, z - float(cfg["gunner_z"])).length() < 0.15:
						return PILOT
					# head armour behind the pilot
					if absf(z - (hz + 0.22)) < 0.04 and ax < 0.2 and y < ybase + 0.34:
						return FRAME
					if not in_fus:
						return -1
				for zf: float in cfg["frames"]:
					if absf(z - zf) < 0.05:
						return FRAME
				if flat and absf(t2 - 0.55) < 0.12 and z > cfg["frames"][1]:
					return FRAME
				if y < ybase + 0.06:
					return FRAME
				out[1] = CANOPY
				return GLASS
	# cockpit tub under the glass
	if in_fus and z > cz0 + 0.15 and z < cz1 - 0.1 and ax < f.x - 0.09 and y > f.z + f.y * 0.25:
		var hz2: float = cfg["head_z"]
		if Vector2(x, (y - (f.z + f.y * 0.55)) * 0.8).length() < 0.24 and absf(z - hz2) < 0.2:
			return PILOT
		return -1
	# ---- glazed bomb-aimer's nose (bomber)
	if in_fus and cfg.has("glass_nose") and z < float(cfg["glass_nose"]) and rel > -0.8:
		var ix := ax / maxf(f.x - 0.1, 0.05)
		var iy := absf(dy) / maxf(f.y - 0.1, 0.05)
		if pow(ix, 2.4) + pow(iy, 2.4) < 1.0 and z > nose + 0.12:
			return -1
		var ang := atan2(x, dy)
		if fposmod(z - nose, 0.4) < 0.07 or fposmod(ang, PI / 5.0) < 0.06:
			return FRAME
		out[1] = CANOPY
		return GLASS
	# ---- fuselage
	if in_fus:
		for zl: float in cfg["panels"]:
			if absf(z - zl) < maxf(0.03, vs * 0.8):
				out[0] = 0.62
		# rivet rows beside the panel lines
		for zl2: float in cfg["panels"]:
			if absf(z - zl2 - vs * 1.8) < vs * 0.7 and fposmod((y + x) / (vs * 1.4), 2.0) < 1.0:
				out[0] *= 0.88
		if z < cfg["panels"][2] and absf(rel - 0.15) < 0.06 and ax > f.x * 0.6:
			out[0] = 0.75     # cowling split line
		out[0] *= 0.97 + 0.04 * _hash(int(floor(z / 0.6)), int(floor(y / 0.35)) + 7)
		# radial engine: the cooling fan and cylinders behind the spinner
		if cfg.has("radial") and z < spin + 0.08 and Vector2(x, y - float(cfg["spin_y"])).length() > float(cfg["spin_r"]) - 0.02:
			var a2 := atan2(x, y - float(cfg["spin_y"]))
			out[0] = 0.6 if fposmod(a2, TAU / 14.0) < 0.22 else 1.0
			return DARK
		# exhaust soot streaking back along the sides
		if cfg.has("exhaust"):
			var ex: Array = cfg["exhaust"]
			if z > ex[1] - 0.1 and z < ex[1] + 2.2 and absf(rel - 0.15 - (z - ex[1]) * 0.05) < 0.18 + (z - ex[1]) * 0.08 and ax > f.x * 0.7:
				out[0] *= lerpf(0.45, 1.0, smoothstep(ex[1], ex[1] + 2.2, z))
		if cfg.has("nose_paint") and z < float(cfg["nose_paint"]):
			return BAND
		if rel > 0.62:
			return _camo(x, y, z, 0)
		if rel > -0.1:
			return _camo(x, y, z, 1)
		if rel > -0.5:
			return _camo(x, y, z, 2)
		return UNDER
	# ---- belly radiator (Yak)
	if cfg.has("belly") and z > -0.75 and z < 0.8 and ax < 0.28:
		var dep := 0.17 * smoothstep(-0.75, -0.45, z) * (1.0 - smoothstep(0.4, 0.8, z))
		if y < f.z - f.y + 0.1 and y > f.z - f.y - dep:
			out[0] = 0.85 if absf(z + 0.6) > 0.05 else 0.5
			return UNDER
	# oil cooler under the nose (Bf 109)
	if cfg.has("bulges") and z > -3.55 and z < -2.65 and ax < 0.2:
		if y < f.z - f.y + 0.1 and y > f.z - f.y - 0.11:
			out[0] = 0.85
			return UNDER
	# ---- exhaust stacks
	if cfg.has("exhaust"):
		var ex2: Array = cfg["exhaust"]
		if z > ex2[0] and z < ex2[1] and absf(y - (f.z + ex2[2])) < 0.07:
			var fz := fmod(z - ex2[0], (ex2[1] - ex2[0]) / 6.0)
			if fz < (ex2[1] - ex2[0]) / 6.0 * 0.6 and ax > f.x - 0.06 and ax < f.x + 0.07:
				return EXHAUST
	# ---- engine nacelles (bomber) / undercarriage fairings (Il-2)
	if cfg.has("nacelles"):
		for nc: Array in cfg["nacelles"]:
			var ncx: float = nc[0]
			var ncy: float = nc[1]
			var z0: float = nc[2]
			var z1: float = nc[3]
			var nr: float = nc[4]
			if absf(ax - ncx) > nr + 0.1:
				continue
			var dn := Vector2(ax - ncx, y - ncy).length()
			if nc[5] and z < z0 and z > z0 - nr * 0.7:
				var ts := (z - (z0 - nr * 0.7)) / (nr * 0.7)
				if dn <= nr * 0.34 * pow(clampf(1.0 - (1.0 - ts) * (1.0 - ts), 0.0, 1.0), 0.6):
					return SPINNER
				continue
			if z >= z0 and z <= z1:
				var s := (z - z0) / (z1 - z0)
				var prof := lerpf(0.78, 1.0, smoothstep(0.0, 0.12, s)) * (1.0 - smoothstep(0.5, 1.0, s) * 0.85)
				if dn <= nr * prof:
					if nc[5] and z < z0 + 0.08 and dn < nr * 0.8:
						return DARK
					if absf(s - 0.28) < 0.012 or absf(s - 0.12) < 0.012:
						out[0] = 0.7
					if nc[5] and z < z0 + 1.6 and absf((y - ncy) / nr - 0.1) < 0.25 and z > z0 + 0.4:
						out[0] *= lerpf(0.55, 1.0, smoothstep(z0 + 0.4, z0 + 1.6, z))
					var rn := (y - ncy) / (nr * prof)
					return _camo(x, y, z, 0 if rn > 0.45 else (1 if rn > -0.1 else 3))
	# ---- wings (the dihedral is bent into the mesh)
	var w: Dictionary = cfg["wing"]
	var e := ax / float(w["semi"])
	if e < 1.0:
		var lc := _wing_lc(w, e)
		var le := lc.x
		var c := lc.y
		var yc: float = w["y"]
		# pitot tube on the left wing
		if x < 0.0 and absf(e - 0.82) < 0.01 and z < le and z > le - 0.3 and absf(y - yc) < 0.04:
			return DARK
		if c > 0.05 and z >= le and z <= le + c:
			var u := (z - le) / c
			var tmax: float = lerpf(w["t0"], w["t1"], e)
			var th := tmax * 1.4 * sqrt(u) * (1.0 - u) + 0.04
			var top := yc + th * 0.62
			var bot := yc - th * 0.38
			if y >= bot and y <= top:
				var ail: Array = w["ail"]
				if e > ail[0] and e < ail[1] and u > ail[2]:
					out[1] = AIL_R if x > 0.0 else AIL_L
				# ribs, spar, flap / aileron and gun-panel lines
				var rib := 0.42 * _ck
				if fposmod(ax, rib) < maxf(0.03, vs * 0.8) and u > 0.05 and u < 0.7 and e > 0.12:
					out[0] = 0.72
				if absf(u - 0.3) < 0.02 or (absf(u - 0.55) < 0.015 and e < ail[0]):
					out[0] = 0.76
				if fposmod(ax + 0.1, rib * 0.5) < maxf(0.02, vs * 0.6) and absf(u - 0.33) < 0.02:
					out[0] *= 0.8
				if e > 0.1 and absf(u - float(ail[2])) < 0.03:
					out[0] = 0.68
				if absf(e - float(ail[0])) < 0.008 and u > ail[2]:
					out[0] = 0.68
				out[0] *= 0.97 + 0.04 * _hash(int(floor(ax / 1.2)), int(floor(u * 3.0)))
				if e > 0.97 and u < 0.35:
					return NAV_G if x > 0.0 else NAV_R
				if y > yc:
					# worn paint by the wing root (walkway)
					if e < 0.24 and u > 0.15 and u < 0.6 and _hash(int(floor(x / 0.1)), int(floor(z / 0.1))) > 0.84:
						out[0] *= 1.4
					return _camo(x, 0.0, z, 0)
				return UNDER
			# underwing radiators (Bf 109)
			if cfg.has("radiators") and absf(ax - 1.07) < 0.33 and z > -1.6 and z < -0.35 and y < bot and y > bot - 0.2 * smoothstep(-1.6, -1.35, z):
				out[0] = 0.8 if fposmod(ax, 0.1) > 0.03 else 0.55
				return UNDER
	# ---- stores: rockets on rails, bombs on racks (Il-2)
	if cfg.has("stores"):
		for st: Array in cfg["stores"]:
			var sx: float = st[1]
			var sy: float = st[2]
			var sz: float = st[3]
			var sl: float = st[4]
			var sr: float = st[5]
			if absf(ax - sx) > sr * 2.5 or z < sz - 0.05 or z > sz + sl + 0.05:
				continue
			var t3 := (z - sz) / sl
			var ds := Vector2(ax - sx, y - sy).length()
			if st[0] == "r":
				# rail up to the wing
				if absf(ax - sx) < 0.022 and y > sy and y < sy + sr + 0.22 and t3 > 0.08 and t3 < 0.92:
					return DARK
				if t3 >= 0.0 and t3 <= 1.0:
					if t3 < 0.16 and ds <= sr * sqrt(t3 / 0.16):
						return INS_IN
					if t3 >= 0.16 and ds <= sr:
						return ACCENT
					if t3 > 0.84 and ds < sr * 2.0 and (absf(ax - sx) < 0.012 or absf(y - sy) < 0.012):
						return ACCENT
			else:
				# bomb with its rack
				if absf(ax - sx) < 0.03 and y > sy + sr * 0.7 and y < sy + sr + 0.2 and t3 > 0.3 and t3 < 0.62:
					return DARK
				if t3 >= 0.0 and t3 <= 1.0:
					var br := sr
					if t3 < 0.3:
						br = sr * sqrt(maxf(1.0 - pow((0.3 - t3) / 0.3, 2.0), 0.0))
					elif t3 > 0.66:
						br = sr * lerpf(1.0, 0.45, smoothstep(0.66, 0.88, t3))
					if t3 <= 0.88 and ds <= br:
						return INS_OUT
					if t3 > 0.82 and ds < sr * 1.15 and (absf(ax - sx) < 0.015 or absf(y - sy) < 0.015):
						return INS_OUT
	# ---- horizontal stabilisers + elevators
	var sb: Dictionary = cfg["stab"]
	var hs := ax / float(sb["semi"])
	if hs < 1.0:
		var slc := _wing_lc(sb, hs)
		var su := (z - slc.x) / maxf(slc.y, 0.01)
		var sy2: float = sb["y"]
		var sth: float = float(sb["t"]) * (1.0 - 0.4 * hs) * (1.4 * sqrt(maxf(su, 0.0)) * (1.0 - su)) + 0.035
		if slc.y > 0.04 and su >= 0.0 and su <= 1.0 and absf(y - sy2) < sth:
			var hz3: float = sb["le0"] + float(sb["hinge"]) * float(sb["c0"])
			if z > hz3 and ax > 0.07:
				out[1] = ELEV
			if absf(z - hz3) < maxf(0.035, vs):
				out[0] = 0.7
			if y < sy2:
				return UNDER
			return _camo(x, 0.0, z, 0)
	# ---- fin + rudder
	var fn: Dictionary = cfg["fin"]
	var fy0: float = fn["y"]
	var fe := (y - fy0) / float(fn["h"])
	if fe >= -0.15 and fe < 1.0:
		var flc := _wing_lc(fn, maxf(fe, 0.0))
		var fu := (z - flc.x) / maxf(flc.y, 0.01)
		var fth: float = float(fn["t"]) * (1.4 * sqrt(maxf(fu, 0.0)) * (1.0 - fu)) + 0.03
		if flc.y > 0.04 and fu >= 0.0 and fu <= 1.0 and ax < fth and (fe >= 0.0 or z > float(fn["le0"]) - 0.4):
			var hz4: float = lerpf(fn["le0"] + float(fn["hinge"]) * float(fn["c0"]), fn["le1"] + float(fn["hinge"]) * float(fn["c1"]), clampf(fe, 0.0, 1.0))
			if z > hz4 and fe > 0.02:
				out[1] = RUDDER
			if absf(z - hz4) < maxf(0.035, vs):
				out[0] = 0.7
			return _camo(x, y * 1.5, z, 1)
	# ---- antenna mast behind the canopy
	if ax < maxf(0.03, vs * 0.6) and absf(z - (cz1 + 0.35)) < maxf(0.05, vs):
		var f2 := _lerp_station(cfg["fus"], cz1 + 0.35)
		if y > f2.z + f2.y * 0.8 and y < f2.z + f2.y + 0.3 * _ck:
			return DARK
	return -1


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
	return Vector3((i - nx * 0.5) * vs, j * vs + gy, (k - nz * 0.5) * vs)


## Arrays (one per part) for Mesh.add_surface_from_arrays.
func build() -> Array:
	grid.resize(nx * ny * nz)
	grid.fill(255)
	part.resize(nx * ny * nz)
	part.fill(0)
	shade.resize(nx * ny * nz)
	var out := [1.0, 0]
	for k in nz:
		for j in ny:
			for i in nx:
				var c := _pos(i + 0.5, j + 0.5, k + 0.5)
				var m := _solid(c.x, c.y, c.z, out)
				if m >= 0:
					var id := _idx(i, j, k)
					grid[id] = m
					shade[id] = out[0]
					part[id] = out[1]
	var res: Array = []
	for p in PARTS:
		res.append(_mesh_part(p))
	return res


const DIRS := [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]


var _kernel: Array[Vector3i] = []


func _mesh_part(p: int) -> Array:
	if _kernel.is_empty():
		# offsets within ~2.3 voxels: the volume's gradient = smooth normal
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
				var exposed := false
				for d: Vector3i in DIRS:
					if not _occ_part(i + d.x, j + d.y, k + d.z, p):
						exposed = true
						break
				if not exposed:
					continue
				var g := Vector3.ZERO
				for o: Vector3i in _kernel:
					if _occ(i + o.x, j + o.y, k + o.z):
						g += Vector3(o)
				var sm := -g.normalized() if g.length() > 0.5 else Vector3.ZERO
				var shd := shade[id]
				for di in 6:
					var d: Vector3i = DIRS[di]
					if _occ_part(i + d.x, j + d.y, k + d.z, p):
						continue
					var fn := Vector3(d)
					var n := sm if sm != Vector3.ZERO and sm.dot(fn) > -0.2 else fn
					_face(i, j, k, d, di, n, shd, m, verts, norms, cols, uvs)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_TEX_UV] = uvs
	return arr


func _face(i: int, j: int, k: int, d: Vector3i, di: int, n: Vector3, shd: float, m: int,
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
		corners.append(bend(_pos(pp[0], pp[1], pp[2]), cfg["bend_x"], cfg["dihedral"]))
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
		ao.append(0.8 + 0.0667 * lvl) # soft: the voxel steps do not read as terraces
	var order := [0, 1, 2, 0, 2, 3] if ao[0] + ao[2] >= ao[1] + ao[3] else [0, 1, 3, 1, 2, 3]
	# corners run counter-clockwise seen from +axis; Godot's front faces are
	# clockwise, so flip the faces that point along +axis
	if (d.x + d.y + d.z) > 0:
		order.reverse()
	for o in order:
		verts.append(corners[o])
		norms.append(n)
		cols.append(Color(shd, shd, shd, ao[o]))
		uvs.append(Vector2(di, m))
