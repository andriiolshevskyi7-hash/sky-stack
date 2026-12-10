class_name ProtoVoxelPlane
## PROTOTYPE (look test, not used by the game): a WWII-style propeller
## fighter built as a real voxel model (10 cm voxels) and meshed into cube
## faces: smooth normals from the voxel volume (so curved panels shade
## smoothly while the silhouette stays voxel-crisp), per-vertex voxel AO,
## splinter camouflage on top, mottled sides, light underside, panel lines,
## insignia. Colours come from a per-instance palette (material ids), so
## friend / foe share one mesh.
##
## Vertex data: COLOR.rgb = shade (panel lines / wear), COLOR.a = AO,
## UV.x = face direction index, UV.y = material id.

const V := 0.1
const NX := 104
const NY := 30
const NZ := 94
# material ids
enum { CAMO_A, CAMO_B, UNDER, ACCENT, GLASS, FRAME, EXHAUST, SPINNER, INS_OUT, INS_IN, SPIN_TIP, DARK }

var grid := PackedByteArray()
var shade := PackedFloat32Array()


static func _lerp_station(st: Array, z: float) -> Vector3:
	# stations: [z, half width, half height, centre y]
	if z <= st[0][0]:
		return Vector3(st[0][1], st[0][2], st[0][3])
	for i in st.size() - 1:
		var a: Array = st[i]
		var b: Array = st[i + 1]
		if z <= b[0]:
			var t: float = (z - a[0]) / (b[0] - a[0])
			return Vector3(lerpf(a[1], b[1], t), lerpf(a[2], b[2], t), lerpf(a[3], b[3], t))
	var l: Array = st[st.size() - 1]
	return Vector3(l[1], l[2], l[3])


const FUS := [
	[-4.62, 0.04, 0.04, 0.06], [-4.45, 0.22, 0.22, 0.06], [-4.18, 0.36, 0.36, 0.07],
	[-4.12, 0.44, 0.50, 0.08], [-3.6, 0.50, 0.60, 0.10], [-2.6, 0.53, 0.63, 0.12], [-1.8, 0.53, 0.63, 0.12],
	[-1.0, 0.50, 0.60, 0.10], [0.0, 0.45, 0.55, 0.06], [1.5, 0.34, 0.43, 0.06],
	[3.0, 0.20, 0.30, 0.12], [4.15, 0.08, 0.17, 0.20], [4.45, 0.03, 0.08, 0.22],
]


func _wing_le(s: float) -> float:
	return -1.95 + 0.42 * s


func _wing_chord(s: float) -> float:
	# straight taper with a rounded tip
	var c := lerpf(2.15, 1.05, s)
	if s > 0.88:
		c *= sqrt(maxf(1.0 - pow((s - 0.88) / 0.12, 2.0), 0.0))
	return c


func _camo(x: float, z: float) -> bool:
	var f := sin(0.9 * x + 1.7 * z) + sin(-1.3 * x + 0.8 * z + 1.0) + 0.6 * sin(2.3 * z + 0.5 * x + 2.0)
	return f > 0.15


func _hash(a: int, b: int) -> float:
	var h := (a * 374761393 + b * 668265263) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	return float(h % 10000) / 10000.0


## Material at a point (metres, plane space: x right, y up, -z forward),
## or -1 for empty. Also returns a shade factor through `sh`.
func _solid(x: float, y: float, z: float, sh: Array) -> int:
	sh[0] = 1.0
	var ax := absf(x)
	var f := _lerp_station(FUS, z)
	var in_fus := z > -4.62 and z < 4.45 and pow(x / f.x, 2.0) + pow((y - f.z) / f.y, 2.0) <= 1.0
	# spinner
	if in_fus and z < -4.16:
		return SPIN_TIP if z < -4.5 else SPINNER
	# canopy: greenhouse over the cockpit
	if z > -1.78 and z < -0.15:
		var rise := smoothstep(-1.78, -1.38, z) * (1.0 - smoothstep(-0.65, -0.15, z))
		var ybase := f.z + f.y * 0.45
		var htop := f.y * 0.55 + 0.40 * rise
		if y >= ybase and y <= ybase + htop:
			var wc := 0.36 * sqrt(maxf(1.0 - pow((y - ybase) / htop, 2.0), 0.0))
			if ax <= wc:
				for zf in [-1.74, -1.36, -0.95, -0.55, -0.2]:
					if absf(z - zf) < 0.055:
						return FRAME
				if z < -1.36 and ax < 0.045 and y > ybase + htop * 0.5:
					return FRAME
				if y < ybase + 0.07:
					return FRAME
				return GLASS
	if in_fus:
		for zl in [-3.95, -3.15, -2.25, -1.85, 0.15, 1.0, 2.2, 3.25]:
			if absf(z - zl) < 0.05:
				sh[0] = 0.72
		sh[0] *= 0.94 + 0.1 * _hash(int(floor(z / 0.8)), int(floor(y / 0.4)) + 7)
		# insignia on the fuselage sides
		var r := Vector2(z - 1.75, y - f.z).length()
		if ax > f.x * 0.55 and r < 0.34:
			return INS_IN if r < 0.22 else INS_OUT
		var rel := (y - f.z) / f.y
		if z < -3.1 and rel < -0.2:
			return ACCENT
		if rel > 0.25:
			return CAMO_A if _camo(x, z) else CAMO_B
		if rel > -0.35:
			# mottled sides
			var m := _hash(int(floor(z / 0.32)), int(floor(y / 0.28)))
			return CAMO_B if m > 0.62 else (CAMO_A if m > 0.5 else UNDER)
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
		if c > 0.05 and z >= le and z <= le + c:
			var u := (z - le) / c
			var yc := -0.42 + ax * 0.105
			var tmax := lerpf(0.30, 0.11, s)
			var th := tmax * 1.4 * sqrt(u) * (1.0 - u) + 0.04
			var top := yc + th * 0.62
			var bot := yc - th * 0.38
			if y >= bot and y <= top:
				for xl in [1.25, 2.45, 3.65]:
					if absf(ax - xl) < 0.05:
						sh[0] = 0.8
				if ax > 0.6 and absf(u - 0.74) < 0.035:
					sh[0] = 0.68
				sh[0] *= 0.95 + 0.08 * _hash(int(floor(ax / 1.2)), int(floor(u * 3.0)))
				var ri := Vector2(ax - 3.45, (u - 0.45) * c).length()
				if ri < 0.42:
					return INS_IN if ri < 0.28 else INS_OUT
				if y > yc:
					return CAMO_A if _camo(x, z) else CAMO_B
				if s > 0.86:
					return ACCENT
				return UNDER
			# radiators under the wings
			if ax > 1.15 and ax < 1.85 and z > -1.25 and z < -0.35 and y < bot and y > bot - 0.2:
				sh[0] = 0.78
				return UNDER
	# horizontal stabilisers
	var hs := ax / 1.75
	if hs < 1.0:
		var hle := 3.5 + 0.25 * hs
		var hc := 0.85 * sqrt(maxf(1.0 - hs * hs, 0.0))
		if z >= hle and z <= hle + hc and absf(y - 0.42) < 0.06 + 0.03 * (1.0 - hs):
			if absf(z - (hle + hc * 0.68)) < 0.04:
				sh[0] = 0.7
			return CAMO_A if (y > 0.42 and _camo(x, z)) else (CAMO_B if y > 0.42 else UNDER)
	# fin and rudder
	if ax < 0.07 and z > 3.25 and z < 4.5:
		var ft := f.z + f.y * 0.6
		var fh := 1.25 * sqrt(maxf(1.0 - pow((z - 3.95) / 0.62, 2.0), 0.0)) * smoothstep(3.25, 3.7, z) + 0.2
		if y >= ft - 0.05 and y <= ft + fh:
			if absf(z - 4.02) < 0.04:
				sh[0] = 0.7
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


func _pos(i: float, j: float, k: float) -> Vector3:
	return Vector3((i - NX * 0.5) * V, (j - 11.0) * V, (k - NZ * 0.5) * V - 0.05)


func build() -> ArrayMesh:
	grid.resize(NX * NY * NZ)
	grid.fill(255)
	shade.resize(NX * NY * NZ)
	var sh := [1.0]
	for k in NZ:
		for j in NY:
			for i in NX:
				var c := _pos(i + 0.5, j + 0.5, k + 0.5)
				var m := _solid(c.x, c.y, c.z, sh)
				if m >= 0:
					grid[_idx(i, j, k)] = m
					shade[_idx(i, j, k)] = sh[0]
	return _mesh()


const DIRS := [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]


func _mesh() -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var uvs := PackedVector2Array()
	for k in NZ:
		for j in NY:
			for i in NX:
				var m := grid[_idx(i, j, k)]
				if m == 255:
					continue
				var exposed := false
				for d: Vector3i in DIRS:
					if not _occ(i + d.x, j + d.y, k + d.z):
						exposed = true
						break
				if not exposed:
					continue
				# smooth normal: gradient of the voxel volume around this voxel
				var g := Vector3.ZERO
				for dz in range(-2, 3):
					for dy in range(-2, 3):
						for dx in range(-2, 3):
							if _occ(i + dx, j + dy, k + dz):
								g += Vector3(dx, dy, dz)
				var sm := -g.normalized() if g.length() > 0.5 else Vector3.ZERO
				var shd := shade[_idx(i, j, k)]
				for di in 6:
					var d: Vector3i = DIRS[di]
					if _occ(i + d.x, j + d.y, k + d.z):
						continue
					var fn := Vector3(d)
					var n := sm if sm != Vector3.ZERO and sm.dot(fn) > -0.2 else fn
					_face(i, j, k, di, d, n, shd, m, verts, norms, cols, uvs)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_TEX_UV] = uvs
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return mesh


func _face(i: int, j: int, k: int, di: int, d: Vector3i, n: Vector3, shd: float, m: int,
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
		var p := [0.0, 0.0, 0.0]
		p[a] = plane
		p[ua] = float(c[ua] + q.x)
		p[va] = float(c[va] + q.y)
		corners.append(_pos(p[0], p[1], p[2]))
		# vertex AO from the three voxels around this corner in front of the face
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
	# corners run counter-clockwise seen from +axis: Godot's front faces are
	# clockwise, so flip the faces that point along +axis
	if (d.x + d.y + d.z) > 0:
		order.reverse()
	for o in order:
		verts.append(corners[o])
		norms.append(n)
		cols.append(Color(shd, shd, shd, ao[o]))
		uvs.append(Vector2(di, m))
