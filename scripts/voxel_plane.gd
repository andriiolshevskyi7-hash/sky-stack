class_name VoxelPlane
## The propeller fighter as a real voxel model (10 cm voxels, ~9.3 m long),
## meshed into cube faces with smooth normals taken from the voxel volume
## (curved panels shade smoothly, the silhouette stays voxel-crisp) and
## per-vertex voxel AO. Five parts: the airframe plus ailerons, elevators and
## rudder on their hinge lines (VoxelModel moves them). Colours come from a
## per-instance palette of material ids, so friend / foe share the meshes.
## Built once (~1-2 s) and cached in user://cache.
##
## Vertex data: COLOR.rgb = shade (panel lines, soot, wear), COLOR.a = AO,
## UV.x = face direction index, UV.y = material id.

const VERSION := 7
## Wing dihedral is applied to the mesh after voxelising (no voxel steps).
const DIHEDRAL := 0.105
const BEND_X := 0.55
const V := 0.07
const NX := 150
const NY := 45
const NZ := 136
## Length of the model in metres and its size in game units (Jet: 40).
const LENGTH := 9.3
const GAME_LEN := 40.0
const SCALE := GAME_LEN / LENGTH

enum { CAMO_A, CAMO_B, UNDER, ACCENT, GLASS, FRAME, EXHAUST, SPINNER, INS_OUT, INS_IN, SPIN_TIP, DARK, PILOT, NAV_R, NAV_G, BAND }
enum { BODY, AIL_L, AIL_R, ELEV, RUDDER, CANOPY }
const PARTS := 6

## Hinge lines (plane space, metres): [point, axis] per moving part.
static var hinges := {}

static var _meshes: Array = []
static var _task := -1
static var _arrays: Array = []

var grid := PackedByteArray()
var part := PackedByteArray()
var shade := PackedFloat32Array()


static func _cache_path() -> String:
	return "user://cache/voxel_plane_v%d_%d.res" % [VERSION, PARTS]


## Start loading / building the meshes; true once they are ready. The
## voxelising runs on a worker thread the first time (then it's cached), so
## the game keeps running (planes show their sprite stacks meanwhile).
static func prepare() -> bool:
	if not _meshes.is_empty():
		return true
	if hinges.is_empty():
		_define_hinges()
	if _task < 0:
		if FileAccess.file_exists(_cache_path()):
			var m := load(_cache_path()) as ArrayMesh
			if m != null and m.get_surface_count() == PARTS:
				for i in PARTS:
					var am := ArrayMesh.new()
					am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, m.surface_get_arrays(i))
					_meshes.append(am)
				return true
		_task = WorkerThreadPool.add_task(_build_arrays)
		return false
	if not WorkerThreadPool.is_task_completed(_task):
		return false
	WorkerThreadPool.wait_for_task_completion(_task)
	var pack := ArrayMesh.new()
	for i in PARTS:
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _arrays[i])
		_meshes.append(am)
		pack.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _arrays[i])
	_arrays.clear()
	DirAccess.make_dir_recursive_absolute("user://cache")
	ResourceSaver.save(pack, _cache_path())
	return true


static func _build_arrays() -> void:
	var t0 := Time.get_ticks_msec()
	_arrays = VoxelPlane.new().build()
	print("VoxelPlane: built in %d ms" % (Time.get_ticks_msec() - t0))


## The part meshes (blocks until they are ready: tests, tools).
static func meshes() -> Array:
	while not prepare():
		OS.delay_msec(20)
	return _meshes


static func _define_hinges() -> void:
	var vp := VoxelPlane.new()
	# ailerons: along the 74 % chord line between 2.55 m and 4.55 m span
	for side in [-1.0, 1.0]:
		var a0 := 2.55
		var a1 := 4.55
		var p0 := bend(Vector3(a0 * side, -0.42, vp._wing_le(a0 / 5.0) + 0.74 * vp._wing_chord(a0 / 5.0)))
		var p1 := bend(Vector3(a1 * side, -0.42, vp._wing_le(a1 / 5.0) + 0.74 * vp._wing_chord(a1 / 5.0)))
		hinges[AIL_R if side > 0 else AIL_L] = [p0, (p1 - p0).normalized() * side]
	hinges[ELEV] = [Vector3(0, 0.42, 4.08), Vector3(1, 0, 0)]
	hinges[RUDDER] = [Vector3(0, 0.4, 4.02), Vector3(0, 1, 0)]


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


const FUS := [
	[-4.66, 0.03, 0.03, 0.08], [-4.5, 0.2, 0.2, 0.08], [-4.25, 0.36, 0.36, 0.08], [-4.12, 0.41, 0.41, 0.08],
	[-4.05, 0.43, 0.47, 0.09], [-3.5, 0.5, 0.58, 0.11], [-2.6, 0.53, 0.63, 0.12], [-1.8, 0.53, 0.63, 0.12],
	[-1.0, 0.5, 0.6, 0.1], [0.0, 0.44, 0.54, 0.06], [1.5, 0.31, 0.41, 0.07],
	[3.0, 0.17, 0.27, 0.13], [4.15, 0.07, 0.16, 0.2], [4.45, 0.03, 0.07, 0.22],
]
const PANEL_Z := [-3.95, -3.15, -2.25, -1.85, 0.15, 1.0, 2.2, 3.25]
const FRAMES_Z := [-1.74, -1.36, -0.95, -0.55, -0.2]
const WING_LINES := [1.25, 2.45, 3.65]


func _wing_le(s: float) -> float:
	return -1.95 + 0.42 * s


func _wing_chord(s: float) -> float:
	var c := lerpf(2.15, 1.05, s)
	if s > 0.88:
		c *= sqrt(maxf(1.0 - pow((s - 0.88) / 0.12, 2.0), 0.0))
	return c


func _camo(x: float, z: float) -> bool:
	var f := sin(0.9 * x + 1.7 * z) + sin(-1.3 * x + 0.8 * z + 1.0) + 0.6 * sin(2.3 * z + 0.5 * x + 2.0)
	return f > 0.15


static func _hash(a: int, b: int) -> float:
	var h := (a * 374761393 + b * 668265263) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	return float(h % 10000) / 10000.0


## Material at a point (metres, plane space: x right, y up, -z forward),
## or -1 for empty; out[0] = shade, out[1] = part.
func _solid(x: float, y: float, z: float, out: Array) -> int:
	out[0] = 1.0
	out[1] = BODY
	var ax := absf(x)
	var f := _lerp_station(FUS, z)
	var in_fus := z > -4.62 and z < 4.45 and pow(x / f.x, 2.0) + pow((y - f.z) / f.y, 2.0) <= 1.0
	if in_fus and z < -4.1:
		return SPIN_TIP if z < -4.55 else SPINNER
	# canopy greenhouse, pilot, head armour, gunsight
	if z > -1.78 and z < -0.15:
		var rise := smoothstep(-1.78, -1.38, z) * (1.0 - smoothstep(-0.65, -0.15, z))
		var ybase := f.z + f.y * 0.45
		var htop := f.y * 0.55 + 0.40 * rise
		if y >= ybase and y <= ybase + htop:
			var wc := 0.36 * sqrt(maxf(1.0 - pow((y - ybase) / htop, 2.0), 0.0))
			if ax <= wc:
				var inner := ax < wc - 0.07 and y < ybase + htop - 0.07
				if inner:
					if Vector3(x, y - (ybase + 0.3), z + 0.95).length() < 0.17:
						return PILOT
					if absf(z + 0.6) < 0.04 and ax < 0.17 and y < ybase + 0.36:
						return FRAME
					if absf(z + 1.32) < 0.05 and ax < 0.05 and absf(y - (ybase + 0.2)) < 0.05:
						return DARK
					if not in_fus:
						return -1
				for zf in FRAMES_Z:
					if absf(z - zf) < 0.055:
						return FRAME
				if z < -1.36 and ax < 0.045 and y > ybase + htop * 0.5:
					return FRAME
				if y < ybase + 0.07:
					return FRAME
				out[1] = CANOPY
				return GLASS
	if in_fus and z > -1.55 and z < -0.62 and ax < f.x - 0.09 and y > f.z + f.y * 0.15:
		if Vector2(x, (y - (f.z + f.y * 0.45)) * 0.8).length() < 0.24 and z > -1.12 and z < -0.75:
			return PILOT
		if absf(z + 0.66) < 0.05:
			return FRAME
		return -1
	if in_fus:
		for zl in PANEL_Z:
			if absf(z - zl) < 0.05:
				out[0] = 0.72
		var rel := (y - f.z) / f.y
		out[0] *= 0.97 + 0.04 * _hash(int(floor(z / 0.8)), int(floor(y / 0.4)) + 7)
		# MG troughs on the cowling
		if z < -2.85 and z > -3.95 and rel > 0.55 and absf(ax - 0.17) < 0.05:
			out[0] *= 0.55
		# exhaust soot streaking back along the sides
		if z > -2.7 and z < -0.9 and rel > -0.05 and rel < 0.45 and ax > f.x * 0.75:
			out[0] *= lerpf(0.5, 1.0, smoothstep(-2.7, -0.9, z))
		# fuselage band (side marking)
		if z > 2.45 and z < 2.75:
			return BAND
		var r := Vector2(z - 1.75, y - f.z).length()
		if ax > f.x * 0.55 and r < 0.34:
			return INS_IN if r < 0.22 else INS_OUT
		if z < -3.1 and rel < -0.2:
			return ACCENT
		if rel > 0.25:
			return CAMO_A if _camo(x, z) else CAMO_B
		if rel > -0.35:
			# soft mottling: round blotches of both greens over the light side
			var m := sin(z * 7.1 + y * 3.3) * sin(z * 4.3 - y * 6.7 + 1.3) + 0.5 * sin(z * 11.0 + y * 9.0 + x)
			return CAMO_B if m > 0.38 else (CAMO_A if m > -0.3 else UNDER)
		return UNDER
	# exhaust stubs along the cowling
	if z > -3.75 and z < -2.6 and y > 0.2 and y < 0.34:
		var fz := fmod(z + 3.75, 0.2)
		if fz < 0.12 and ax > f.x - 0.05 and ax < f.x + 0.08:
			return EXHAUST
	# wings (low wing, 6 deg dihedral)
	var b := 5.0
	var s := ax / b
	if s < 1.0:
		var le := _wing_le(s)
		var c := _wing_chord(s)
		var yc := -0.42
		# wing cannon barrels ahead of the leading edge
		if absf(ax - 2.0) < 0.06 and z < le and z > le - 0.42 and absf(y - yc) < 0.06:
			return DARK
		# pitot tube on the left wing
		if x < 0.0 and absf(ax - 4.1) < 0.04 and z < le and z > le - 0.35 and absf(y - yc + 0.05) < 0.04:
			return DARK
		if c > 0.05 and z >= le and z <= le + c:
			var u := (z - le) / c
			var tmax := lerpf(0.30, 0.11, s)
			var th := tmax * 1.4 * sqrt(u) * (1.0 - u) + 0.04
			var top := yc + th * 0.62
			var bot := yc - th * 0.38
			if y >= bot and y <= top:
				if ax > 2.55 and ax < 4.55 and u > 0.74:
					out[1] = AIL_R if x > 0.0 else AIL_L
				for xl in WING_LINES:
					if absf(ax - xl) < 0.05:
						out[0] = 0.8
				if ax > 0.6 and absf(u - 0.74) < 0.035:
					out[0] = 0.68
				out[0] *= 0.97 + 0.04 * _hash(int(floor(ax / 1.2)), int(floor(u * 3.0)))
				if s > 0.96 and u < 0.35:
					return NAV_G if x > 0.0 else NAV_R
				var ri := Vector2(ax - 3.45, (u - 0.45) * c).length()
				if ri < 0.42:
					return INS_IN if ri < 0.28 else INS_OUT
				if y > yc:
					# worn paint by the wing root (walkway)
					if ax < 1.3 and u > 0.2 and u < 0.7 and _hash(int(floor(x / 0.12)), int(floor(z / 0.12))) > 0.86:
						out[0] *= 1.35
					return CAMO_A if _camo(x, z) else CAMO_B
				if s > 0.86:
					return ACCENT
				return UNDER
			if ax > 1.15 and ax < 1.85 and z > -1.25 and z < -0.35 and y < bot and y > bot - 0.2:
				out[0] = 0.78
				return UNDER
	# horizontal stabilisers + elevators
	var hs := ax / 1.75
	if hs < 1.0:
		var hle := 3.5 + 0.25 * hs
		var hc := 0.85 * sqrt(maxf(1.0 - hs * hs, 0.0))
		if z >= hle and z <= hle + hc and absf(y - 0.42) < 0.06 + 0.03 * (1.0 - hs):
			if z > 4.08:
				out[1] = ELEV
			if absf(z - 4.08) < 0.04:
				out[0] = 0.7
			return CAMO_A if (y > 0.42 and _camo(x, z)) else (CAMO_B if y > 0.42 else UNDER)
	# fin + rudder
	if ax < 0.06 + 0.04 * (1.0 - smoothstep(3.0, 3.6, z)) and z > 2.9 and z < 4.5:
		var ft := f.z + f.y * 0.55
		# leading edge sweeps up from a fillet; top is an ellipse
		var le_h := clampf((z - 2.9) / 0.8, 0.0, 1.0)
		var top := 1.05 * sqrt(maxf(1.0 - pow((z - 4.0) / 0.55, 2.0), 0.0))
		var fh := minf(le_h * 1.05, top) + 0.05
		if y >= ft - 0.05 and y <= ft + fh:
			if z > 4.02:
				out[1] = RUDDER
			if absf(z - 4.02) < 0.04:
				out[0] = 0.7
			return CAMO_B if _camo(y * 2.0, z) else CAMO_A
	# antenna mast
	if ax < 0.04 and absf(z - 0.35) < 0.05:
		var f2 := _lerp_station(FUS, 0.35)
		if y > f2.z + f2.y * 0.8 and y < f2.z + f2.y + 0.32:
			return DARK
	return -1


func _idx(i: int, j: int, k: int) -> int:
	return (k * NY + j) * NX + i


func _occ(i: int, j: int, k: int) -> bool:
	if i < 0 or j < 0 or k < 0 or i >= NX or j >= NY or k >= NZ:
		return false
	return grid[_idx(i, j, k)] != 255


func _occ_part(i: int, j: int, k: int, p: int) -> bool:
	if i < 0 or j < 0 or k < 0 or i >= NX or j >= NY or k >= NZ:
		return false
	var id := _idx(i, j, k)
	return grid[id] != 255 and part[id] == p


static func _pos(i: float, j: float, k: float) -> Vector3:
	return Vector3((i - NX * 0.5) * V, j * V - 1.1, (k - NZ * 0.5) * V - 0.05)


## Arrays (one per part) for Mesh.add_surface_from_arrays.
func build() -> Array:
	grid.resize(NX * NY * NZ)
	grid.fill(255)
	part.resize(NX * NY * NZ)
	part.fill(0)
	shade.resize(NX * NY * NZ)
	var out := [1.0, 0]
	for k in NZ:
		for j in NY:
			for i in NX:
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
	for k in NZ:
		for j in NY:
			for i in NX:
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
		ao.append(0.55 + 0.15 * lvl)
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
