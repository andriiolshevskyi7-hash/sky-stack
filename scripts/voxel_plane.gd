class_name VoxelPlane
## The propeller fighters as real voxel models (3.5 cm voxels, 7 cm far away): the Bf 109 G-6
## (Luftwaffe, the player's side) and the Yak-9 (VVS), shaped from their
## three-view drawings and painted voxel by voxel (camouflage, insignia,
## panel lines, soot, wear) - the pixel-art look stays crisp,
## meshed into cube faces with smooth normals taken from the voxel volume
## (curved panels shade smoothly, the silhouette stays voxel-crisp) and
## per-vertex voxel AO. Five parts: the airframe plus ailerons, elevators and
## rudder on their hinge lines (VoxelModel moves them). Colours come from a
## per-instance palette of material ids, so friend / foe share the meshes.
## Built once (~1-2 s) and cached in user://cache.
##
## Vertex data: COLOR.rgb = shade (panel lines, soot, wear), COLOR.a = AO,
## UV.x = face direction index, UV.y = material id.

const VERSION := 10
## Wing dihedral is applied to the mesh after voxelising (no voxel steps).
const DIHEDRAL := 0.105
const BEND_X := 0.55
## Voxel size: fine for the planes close to the camera, coarse for the far
## ones (LOD, swapped by VoxelModel). The grid spans 10.5 x 3.15 x 9.52 m.
const V := 0.035
const V_LO := 0.07
## Length of the model in metres and its size in game units (Jet: 40).
const LENGTH := 9.3
const GAME_LEN := 40.0
const SCALE := GAME_LEN / LENGTH

enum { CAMO_A, CAMO_B, UNDER, ACCENT, GLASS, FRAME, EXHAUST, SPINNER, INS_OUT, INS_IN, SPIN_TIP, DARK, PILOT, NAV_R, NAV_G, BAND }
enum { BODY, AIL_L, AIL_R, ELEV, RUDDER, CANOPY }
const PARTS := 6
const KINDS := ["bf109", "yak9"]

## The two types, from their three-view drawings (metres, plane space: x
## right, y up, -z forward). fus: stations [z, half width, half height,
## centre y]; canopy: [z, height above the sill]; wing / stab / fin: span,
## leading edge z at root and tip, chord at root and tip, where the tip
## starts rounding, height, thickness, hinge (chord fraction) and the
## moving part's span range.
const CFG := {
	"bf109": {
		"nose": -4.55, "spin": -3.93, "spin_r": 0.385, "spin_k": 0.55, "tail": 4.4,
		"fus": [[-3.93, 0.4, 0.41, 0.09], [-3.55, 0.46, 0.49, 0.07], [-2.95, 0.47, 0.535, 0.085], [-2.15, 0.47, 0.58, 0.1],
			[-1.9, 0.46, 0.6, 0.1], [-1.35, 0.44, 0.59, 0.07], [-0.65, 0.42, 0.585, 0.065], [0.05, 0.37, 0.525, 0.105],
			[0.95, 0.31, 0.45, 0.17], [1.95, 0.24, 0.37, 0.25], [2.95, 0.17, 0.3, 0.34], [3.75, 0.11, 0.24, 0.43],
			[4.25, 0.05, 0.14, 0.46], [4.4, 0.01, 0.02, 0.42]],
		"canopy": [[-1.95, 0.0], [-1.8, 0.17], [-1.58, 0.3], [-1.05, 0.32], [-0.75, 0.29], [-0.6, 0.1], [-0.55, 0.0]],
		"frames": [-1.92, -1.57, -0.97, -0.6], "head_z": -1.12,
		"panels": [-3.91, -3.17, -2.13, -1.91, -0.57, 0.07, 0.81, 1.55, 2.31, 3.01, 3.67],
		"exhaust": [-3.65, -2.87, 0.12],
		"wing": {"semi": 4.96, "le0": -2.1, "le1": -1.93, "c0": 1.97, "c1": 0.98, "round": 0.86, "y": -0.38, "t0": 0.28, "t1": 0.11,
			"ail": [0.56, 0.86, 0.72]},
		"stab": {"semi": 1.52, "le0": 3.05, "le1": 3.31, "c0": 0.98, "c1": 0.58, "round": 0.72, "y": 0.66, "t": 0.09, "hinge": 0.6},
		"fin": {"le0": 2.97, "le1": 3.4, "c0": 1.2, "c1": 0.62, "h": 1.0, "y": 0.6, "round": 0.62, "t": 0.07, "hinge": 0.56},
		"radiators": true, "belly": false,
	},
	"yak9": {
		"nose": -4.4, "spin": -3.8, "spin_r": 0.36, "spin_k": 0.8, "tail": 4.15,
		"fus": [[-3.8, 0.36, 0.37, 0.09], [-3.2, 0.42, 0.45, 0.07], [-2.4, 0.44, 0.48, 0.08], [-1.8, 0.45, 0.52, 0.08],
			[-1.1, 0.44, 0.55, 0.07], [-0.4, 0.4, 0.54, 0.06], [0.4, 0.34, 0.47, 0.14], [1.4, 0.26, 0.38, 0.22],
			[2.4, 0.19, 0.295, 0.305], [3.3, 0.12, 0.22, 0.38], [3.9, 0.06, 0.14, 0.42], [4.15, 0.01, 0.02, 0.38]],
		"canopy": [[-1.65, 0.0], [-1.5, 0.2], [-1.3, 0.36], [-0.7, 0.38], [-0.4, 0.3], [-0.25, 0.0]],
		"frames": [-1.63, -1.3, -0.7], "head_z": -0.95,
		"panels": [-3.78, -2.9, -2.1, -1.63, -0.3, 0.5, 1.5, 2.5, 3.3],
		"exhaust": [-3.5, -2.5, 0.2],
		"wing": {"semi": 4.87, "le0": -2.1, "le1": -1.62, "c0": 2.3, "c1": 0.95, "round": 0.84, "y": -0.36, "t0": 0.3, "t1": 0.1,
			"ail": [0.5, 0.84, 0.74]},
		"stab": {"semi": 1.6, "le0": 2.85, "le1": 3.08, "c0": 1.0, "c1": 0.6, "round": 0.6, "y": 0.38, "t": 0.09, "hinge": 0.6},
		"fin": {"le0": 2.75, "le1": 3.35, "c0": 1.32, "c1": 0.55, "h": 1.15, "y": 0.55, "round": 0.5, "t": 0.07, "hinge": 0.55},
		"radiators": false, "belly": true,
	},
}

## Hinge lines per kind (plane space, metres): {part: [point, axis]}.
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


func set_res(v: float) -> VoxelPlane:
	vs = v
	nx = int(round(10.5 / v))
	ny = int(round(3.15 / v))
	nz = int(round(9.52 / v))
	return self
var grid := PackedByteArray()
var part := PackedByteArray()
var shade := PackedFloat32Array()


static func _cache_path(k: String) -> String:
	return "user://cache/voxel_%s_v%d_%d.res" % [k, VERSION, PARTS]


## Mesh set key: the type, plus "_lo" for the far-away version.
static func _key(k: String, lo: bool) -> String:
	return k + ("_lo" if lo else "")


static func kind_for_team(team: int) -> String:
	return "yak9" if team == 1 else "bf109"


## Start loading / building the meshes of a type; true once they are ready.
## The voxelising runs on a worker thread the first time (then it's cached),
## so the game keeps running (planes show their sprite stacks meanwhile).
static func prepare(k: String = "bf109") -> bool:
	# the fine meshes ship prebuilt with the game (tools/build_voxels.gd)
	var fine := "res://assets/planes/voxel_%s.res" % k
	if not _meshes.has(k + "_hi") and ResourceLoader.exists(fine):
		var fm := load(fine) as ArrayMesh
		if fm != null and fm.get_surface_count() == PARTS and int(fm.get_meta("version", 0)) == VERSION:
			var fl: Array = []
			for i in PARTS:
				var am := ArrayMesh.new()
				am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, fm.surface_get_arrays(i))
				fl.append(am)
			_meshes[k + "_hi"] = fl
	return prepare_lo(k)


## The coarse (far) meshes of a type: shipped too, else built in the
## background and cached.
static func prepare_lo(k: String) -> bool:
	if _meshes.has(k):
		return true
	if not hinges.has(k):
		hinges[k] = _define_hinges(k)
	if not _task.has(k):
		# prebuilt with the game (tools/build_voxels.gd), else the user cache
		var shipped := "res://assets/planes/voxel_%s_lo.res" % k
		if ResourceLoader.exists(shipped):
			var sm := load(shipped) as ArrayMesh
			if sm != null and sm.get_surface_count() == PARTS and int(sm.get_meta("version", 0)) == VERSION:
				var sl: Array = []
				for i in PARTS:
					var am := ArrayMesh.new()
					am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, sm.surface_get_arrays(i))
					sl.append(am)
				_meshes[k] = sl
				return true
		if FileAccess.file_exists(_cache_path(k)):
			var m := load(_cache_path(k)) as ArrayMesh
			if m != null and m.get_surface_count() == PARTS:
				var list: Array = []
				for i in PARTS:
					var am := ArrayMesh.new()
					am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, m.surface_get_arrays(i))
					list.append(am)
				_meshes[k] = list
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
	_arrays.erase(k)
	_meshes[k] = list2
	DirAccess.make_dir_recursive_absolute("user://cache")
	ResourceSaver.save(pack, _cache_path(k))
	return true


## Build a type now and pack its parts into one mesh (tools/build_voxels.gd).
static func build_pack(k: String, v: float = V) -> ArrayMesh:
	var vp := VoxelPlane.new().set_res(v)
	vp.kind = k
	var a := vp.build()
	var pack := ArrayMesh.new()
	for i in PARTS:
		pack.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a[i])
	pack.set_meta("version", VERSION)
	return pack


## Both types (the game needs friend and foe).
static func prepare_all() -> bool:
	var ok := true
	for k: String in KINDS:
		ok = prepare(k) and ok
	return ok


static func _build_arrays(k: String) -> void:
	var t0 := Time.get_ticks_msec()
	var vp := VoxelPlane.new().set_res(V_LO)
	vp.kind = k
	var a := vp.build()
	_arrays[k] = a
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
			pts.append(bend(Vector3(e * w["semi"] * side, w["y"], lc.x + ail[2] * lc.y)))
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
static func bend(p: Vector3) -> Vector3:
	return Vector3(p.x, p.y + maxf(absf(p.x) - BEND_X, 0.0) * DIHEDRAL, p.z)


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
	var q := x * 0.83 + z * 0.56
	var r := -x * 0.56 + z * 0.83
	var a := int(floor(q / 1.15 + 0.3 * floor(r / 1.6))) + int(floor(r / 1.6))
	return posmod(a, 2) == 0


## Soft blotches (fuselage-side mottling, the Yak's wavy green / black).
func _blot(x: float, y: float, z: float, f: float) -> float:
	return sin(z * f * 1.0 + y * 3.3) * sin(z * f * 0.6 - y * 6.7 + 1.3) + 0.5 * sin(z * f * 1.5 + y * 9.0 + x)


## Balkenkreuz in a local frame (a, b metres): 0 none, 1 white, 2 black.
## outline: the wing-top style (white corners, black edge only).
func _cross(a: float, b: float, size: float, outline := false) -> int:
	var arm := size * 0.5
	var bar := size * 0.12
	var wb := size * 0.075
	var aa := absf(a)
	var bb := absf(b)
	if aa > arm or bb > arm:
		return 0
	var black := (bb < bar) or (aa < bar)
	if black:
		if outline and bb < bar - 0.07 and aa >= bar:
			return 0
		if outline and aa < bar - 0.07 and bb >= bar:
			return 0
		if outline and aa < bar - 0.07 and bb < bar - 0.07:
			return 0
		return 2
	if bb < bar + wb or aa < bar + wb:
		return 1
	return 0


## Red star (point up = +b) of outer radius R: 0 none, 1 white rim, 2 red.
func _star(a: float, b: float, rad: float) -> int:
	for k in 2:
		var rr := rad * (1.16 if k == 0 else 1.0)
		var ang := atan2(a, b)
		var r := Vector2(a, b).length()
		if r > rr:
			return 0 if k == 0 else 1
		var kk := absf(fposmod(ang + PI / 5.0, TAU / 5.0) - PI / 5.0)
		var p1 := Vector2(rr, 0.0)
		var p2 := Vector2(rr * 0.382 * cos(PI / 5.0), rr * 0.382 * sin(PI / 5.0))
		var q := Vector2(r * cos(kk), r * sin(kk))
		var cr := (p2.x - p1.x) * (q.y - p1.y) - (p2.y - p1.y) * (q.x - p1.x)
		if cr < 0.0:
			return 0 if k == 0 else 1
	return 2


## Material at a point (metres, plane space: x right, y up, -z forward),
## or -1 for empty; out[0] = shade, out[1] = part.
func _solid(x: float, y: float, z: float, out: Array) -> int:
	if cfg.is_empty():
		cfg = CFG[kind]
	var bf := kind == "bf109"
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
		var d := Vector2(x, y - 0.1)
		if d.length() <= r:
			if bf:
				# black-green with the white spiral
				var th := atan2(x, y - 0.1) / TAU
				return SPIN_TIP if fposmod(th + t * 0.8, 1.0) < 0.2 and t > 0.12 else SPINNER
			return SPINNER
		return -1
	var f := _lerp_station(cfg["fus"], z)
	var dy := y - f.z
	var in_fus := z >= spin and z < tail and pow(ax / f.x, 2.4) + pow(absf(dy) / f.y, 2.4) <= 1.0
	var rel := dy / f.y
	# G-6 gun bulges on the cowling shoulders
	if bf and not in_fus and z > -3.1 and z < -2.1:
		if Vector2(ax - 0.24, dy - f.y * 0.82).length() < 0.11 * smoothstep(-3.1, -2.85, z) * (1.0 - smoothstep(-2.35, -2.1, z)) + 0.001:
			return CAMO_A
	# ---- canopy
	var cz0: float = cfg["canopy"][0][0]
	var cz1: float = cfg["canopy"][cfg["canopy"].size() - 1][0]
	if z > cz0 and z < cz1:
		var hc := _lerp_table(cfg["canopy"], z)
		var ybase := f.z + f.y * 0.9
		if y >= ybase and y <= ybase + hc and hc > 0.02:
			var t2 := (y - ybase) / maxf(hc, 0.01)
			var wc := lerpf(f.x * 0.9, f.x * 0.62, t2) if bf else (f.x * 0.88) * sqrt(maxf(1.0 - t2 * t2, 0.0))
			if ax <= wc:
				var inner := ax < wc - 0.07 and y < ybase + hc - 0.07
				if inner:
					var hz: float = cfg["head_z"]
					if Vector3(x, (y - (ybase + 0.2)) * 0.9, z - hz).length() < 0.15:
						return PILOT
					# head armour behind the pilot
					if absf(z - (hz + 0.22)) < 0.04 and ax < 0.2 and y < ybase + 0.34:
						return FRAME
					if not in_fus:
						return -1
				for zf: float in cfg["frames"]:
					if absf(z - zf) < 0.05:
						return FRAME
				if bf and absf(t2 - 0.55) < 0.12 and z > cfg["frames"][1]:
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
	# ---- fuselage
	if in_fus:
		for zl: float in cfg["panels"]:
			if absf(z - zl) < 0.03:
				out[0] = 0.62
		# rivet rows beside the panel lines
		for zl2: float in cfg["panels"]:
			if absf(z - zl2 - 0.06) < 0.025 and fposmod(y * 20.0 + x * 20.0, 2.0) < 1.0:
				out[0] *= 0.88
		if z < cfg["panels"][2] and absf(rel - 0.15) < 0.06 and ax > f.x * 0.6:
			out[0] = 0.75     # cowling split line
		out[0] *= 0.97 + 0.04 * _hash(int(floor(z / 0.6)), int(floor(y / 0.35)) + 7)
		# exhaust soot streaking back along the sides
		var ex: Array = cfg["exhaust"]
		if z > ex[1] - 0.1 and z < ex[1] + 2.2 and absf(rel - 0.15 - (z - ex[1]) * 0.05) < 0.18 + (z - ex[1]) * 0.08 and ax > f.x * 0.7:
			out[0] *= lerpf(0.45, 1.0, smoothstep(ex[1], ex[1] + 2.2, z))
		if bf:
			# yellow lower cowling and the aft band (Eastern Front)
			if z < -2.13 and rel < -0.4:
				return ACCENT
			if z > 2.0 and z < 2.35:
				return ACCENT
			var cr := _cross(z - 1.0, dy - 0.02, 0.84)
			if cr > 0 and ax > f.x * 0.5:
				return INS_IN if cr == 2 else INS_OUT
			# a black chevron ahead of the cross
			if ax > f.x * 0.5 and z > 0.07 and z < 0.43 and absf(absf(dy - 0.02) - (z - 0.07) * 0.6) < 0.05 and absf(dy - 0.02) < 0.22:
				return INS_IN
			if rel > 0.62:
				return CAMO_A if _splinter(x * 0.5, z) else CAMO_B
			if rel > -0.1:
				var m := _blot(x, y, z, 7.1)
				return CAMO_A if m > 0.3 else (BAND if m < -0.5 else CAMO_B)
			if rel > -0.5:
				var m2 := _blot(x, y, z + 3.0, 8.3)
				return CAMO_B if m2 > 0.35 else (BAND if m2 < -0.55 else UNDER)
			return UNDER
		# Yak
		if ax > f.x * 0.5:
			var st := _star(z - 1.3, dy - 0.0, 0.34)
			if st > 0:
				return INS_IN if st == 2 else INS_OUT
		if rel > -0.4:
			return CAMO_B if _blot(x * 0.4, y * 0.3, z, 2.2) > 0.35 else CAMO_A
		return UNDER
	# ---- belly radiator (Yak) / oil cooler (Bf)
	if cfg["belly"] and z > -0.75 and z < 0.8 and ax < 0.28:
		var dep := 0.17 * smoothstep(-0.75, -0.45, z) * (1.0 - smoothstep(0.4, 0.8, z))
		if y < f.z - f.y + 0.1 and y > f.z - f.y - dep:
			out[0] = 0.85 if absf(z + 0.6) > 0.05 else 0.5
			return UNDER
	if bf and z > -3.55 and z < -2.65 and ax < 0.2:
		if y < f.z - f.y + 0.1 and y > f.z - f.y - 0.11:
			return ACCENT
	# ---- exhaust stacks
	var ex2: Array = cfg["exhaust"]
	if z > ex2[0] and z < ex2[1] and absf(y - (f.z + ex2[2])) < 0.07:
		var fz := fmod(z - ex2[0], (ex2[1] - ex2[0]) / 6.0)
		if fz < (ex2[1] - ex2[0]) / 6.0 * 0.6 and ax > f.x - 0.06 and ax < f.x + 0.07:
			return EXHAUST
	# ---- wings (low wing; the dihedral is bent into the mesh)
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
				# ribs, spar, flap / aileron and slat lines
				if fposmod(ax, 0.42) < 0.03 and u > 0.05 and u < 0.7 and e > 0.12:
					out[0] = 0.72
				if absf(u - 0.3) < 0.02 or (absf(u - 0.55) < 0.015 and e < ail[0]):
					out[0] = 0.76
				if fposmod(ax + 0.1, 0.21) < 0.02 and absf(u - 0.33) < 0.02:
					out[0] *= 0.8
				if e > 0.1 and absf(u - float(ail[2])) < 0.03:
					out[0] = 0.68
				if absf(e - float(ail[0])) < 0.008 and u > ail[2]:
					out[0] = 0.68
				if bf and e > 0.5 and e < 0.86 and absf(u - 0.12) < 0.025:
					out[0] = 0.75
				out[0] *= 0.97 + 0.04 * _hash(int(floor(ax / 1.2)), int(floor(u * 3.0)))
				if e > 0.97 and u < 0.35:
					return NAV_G if x > 0.0 else NAV_R
				var wa := ax - float(w["semi"]) * 0.62
				var wb := (u - 0.45) * c
				if y > yc:
					if bf:
						var cr2 := _cross(wa, wb, 0.85, true)
						if cr2 > 0:
							return INS_IN if cr2 == 2 else INS_OUT
					# worn paint by the wing root (walkway)
					if e < 0.24 and u > 0.15 and u < 0.6 and _hash(int(floor(x / 0.1)), int(floor(z / 0.1))) > 0.84:
						out[0] *= 1.4
					if bf:
						return CAMO_A if _splinter(x, z) else CAMO_B
					return CAMO_B if _blot(x * 0.5, 0.0, z * 0.8 + x * 0.3, 2.2) > 0.35 else CAMO_A
				if bf:
					var cr3 := _cross(wa, wb, 0.95)
					if cr3 > 0:
						return INS_IN if cr3 == 2 else INS_OUT
					if e > 0.86:
						return ACCENT
				else:
					var st2 := _star(wa, -wb, 0.42)
					if st2 > 0:
						return INS_IN if st2 == 2 else INS_OUT
				return UNDER
			# underwing radiators (Bf 109)
			if cfg["radiators"] and absf(ax - 1.07) < 0.33 and z > -1.6 and z < -0.35 and y < bot and y > bot - 0.2 * smoothstep(-1.6, -1.35, z):
				out[0] = 0.8 if fposmod(ax, 0.1) > 0.03 else 0.55
				return UNDER
	# ---- horizontal stabilisers + elevators
	var sb: Dictionary = cfg["stab"]
	var hs := ax / float(sb["semi"])
	if hs < 1.0:
		var slc := _wing_lc(sb, hs)
		var su := (z - slc.x) / maxf(slc.y, 0.01)
		var sy: float = sb["y"]
		var sth: float = float(sb["t"]) * (1.0 - 0.4 * hs) * (1.4 * sqrt(maxf(su, 0.0)) * (1.0 - su)) + 0.035
		if slc.y > 0.04 and su >= 0.0 and su <= 1.0 and absf(y - sy) < sth:
			var hz3: float = sb["le0"] + float(sb["hinge"]) * float(sb["c0"])
			if z > hz3 and ax > 0.07:
				out[1] = ELEV
			if absf(z - hz3) < 0.035:
				out[0] = 0.7
			if y < sy:
				return UNDER
			if bf:
				return CAMO_A if _splinter(x, z) else CAMO_B
			return CAMO_B if _blot(x * 0.5, 0.0, z, 2.2) > 0.35 else CAMO_A
	# ---- fin + rudder
	var fn: Dictionary = cfg["fin"]
	var fy0: float = fn["y"]
	var fe := (y - fy0) / float(fn["h"])
	if fe >= -0.15 and fe < 1.0:
		var flc := _wing_lc(fn, maxf(fe, 0.0))
		var fu := (z - flc.x) / maxf(flc.y, 0.01)
		var fth: float = float(fn["t"]) * (1.4 * sqrt(maxf(fu, 0.0)) * (1.0 - fu)) + 0.03
		if flc.y > 0.04 and fu >= 0.0 and fu <= 1.0 and ax < fth and (fe >= 0.0 or z > 2.6):
			var hz4: float = lerpf(fn["le0"] + float(fn["hinge"]) * float(fn["c0"]), fn["le1"] + float(fn["hinge"]) * float(fn["c1"]), clampf(fe, 0.0, 1.0))
			if z > hz4 and fe > 0.02:
				out[1] = RUDDER
			if absf(z - hz4) < 0.035:
				out[0] = 0.7
			if not bf:
				var st3 := _star(z - (fn["le0"] + 0.45), y - (fy0 + 0.48), 0.3)
				if st3 > 0:
					return INS_IN if st3 == 2 else INS_OUT
				return CAMO_B if _blot(0.0, y * 0.5, z, 2.2) > 0.35 else CAMO_A
			var m2 := _blot(x, y * 1.5, z, 7.1)
			return CAMO_A if m2 > 0.3 else (BAND if m2 < -0.5 else CAMO_B)
	# ---- antenna mast behind the canopy
	if ax < 0.03 and absf(z - (cz1 + 0.35)) < 0.05:
		var f2 := _lerp_station(cfg["fus"], cz1 + 0.35)
		if y > f2.z + f2.y * 0.8 and y < f2.z + f2.y + 0.3:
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
	return Vector3((i - nx * 0.5) * vs, j * vs - 1.1, (k - nz * 0.5) * vs - 0.05)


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
		corners.append(bend(_pos(pp[0], pp[1], pp[2])))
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
