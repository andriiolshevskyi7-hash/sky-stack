class_name TerrainLOD
extends MultiMeshInstance3D
## Continuous-LOD heightmap terrain (CDLOD): the map is a quadtree of square
## nodes, all drawn with one small grid mesh; near the camera the nodes are
## small (17.6 m between vertices), far away they are big. Vertices on the
## edge of each LOD range glide (morph) onto the next coarser grid, so there
## are no cracks and nothing pops. The heights come from the baked heightmap
## in the vertex shader. Around the map the terrain continues mirrored
## (8 neighbour tiles) so the mountains never end at the horizon.
## Rebuilt every frame on the CPU: a few hundred instances.

const GRID := 16 # cells per node side
const LEVELS := 8 # leaf = SIZE / 2^(LEVELS-1)
const MAX := 1800
## Distance where LOD 0 ends; each next LOD reaches twice as far.
var range0 := 1100.0
var size := 36000.0
var lods := 1.0 # quality multiplier on the ranges
var nodes_img: Image
var _mm: MultiMesh
var _buf := PackedFloat32Array()
var _n := 0
var _cam := Vector3.ZERO
var _planes: Array[Plane] = []
var _minmax := PackedFloat32Array()
var _nn := 128
var _ranges := PackedFloat32Array()
var drawn := 0


func setup(p_size: float, nodes: Image, mat: Material) -> void:
	size = p_size
	nodes_img = nodes
	_nn = nodes.get_width()
	var img := nodes.duplicate() as Image
	if img.get_format() != Image.FORMAT_RGF:
		img.convert(Image.FORMAT_RGF)
	_minmax = img.get_data().to_float32_array()
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_custom_data = true
	_mm.mesh = _grid_mesh()
	_mm.instance_count = MAX
	_mm.visible_instance_count = 0
	multimesh = _mm
	material_override = mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-size * 2, -500, -size * 2), Vector3(size * 4, 7000, size * 4))
	_buf.resize(MAX * 16)
	set_range0(range0)


func set_range0(r: float) -> void:
	range0 = r
	_ranges.resize(LEVELS + 2)
	for l in LEVELS + 2:
		_ranges[l] = r * pow(2.0, l)
	if material_override is ShaderMaterial:
		(material_override as ShaderMaterial).set_shader_parameter("range0", r)
		(material_override as ShaderMaterial).set_shader_parameter("grid", float(GRID))


## A unit grid (0..1 in x and z), GRID x GRID cells.
func _grid_mesh() -> ArrayMesh:
	var v := PackedVector3Array()
	var idx := PackedInt32Array()
	for z in GRID + 1:
		for x in GRID + 1:
			v.append(Vector3(float(x) / GRID, 0.0, float(z) / GRID))
	for z in GRID:
		for x in GRID:
			var i := z * (GRID + 1) + x
			# alternate the diagonal: no long stripes of aligned triangles
			if (x + z) % 2 == 0:
				idx.append_array([i, i + 1, i + GRID + 2, i, i + GRID + 2, i + GRID + 1])
			else:
				idx.append_array([i, i + 1, i + GRID + 1, i + 1, i + GRID + 2, i + GRID + 1])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	m.custom_aabb = AABB(Vector3(0, -500, 0), Vector3(1, 7000, 1))
	return m


## Select the nodes for this camera and upload them.
func update(cam: Camera3D) -> void:
	if _mm == null:
		return
	_cam = cam.global_position
	_planes.assign(cam.get_frustum())
	_n = 0
	var half := size * 0.5
	# the map, then its mirrored neighbours
	for tz in range(-1, 2):
		for tx in range(-1, 2):
			var ox := -half + tx * size
			var oz := -half + tz * size
			_select(ox, oz, size, LEVELS - 1, tx, tz)
	_mm.visible_instance_count = _n
	RenderingServer.multimesh_set_buffer(_mm.get_rid(), _buf)
	drawn = _n


## Min / max height under a node (from the leaf table; mirrored tiles map
## back into the map).
func _node_y(x: float, z: float, s: float, tx: int, tz: int) -> Vector2:
	var leaf := size / _nn
	var k := int(round(s / leaf))
	var lx := int(round((x + size * 0.5 - tx * size) / leaf))
	var lz := int(round((z + size * 0.5 - tz * size) / leaf))
	if tx != 0:
		lx = _nn - lx - k
	if tz != 0:
		lz = _nn - lz - k
	lx = clampi(lx, 0, _nn - 1)
	lz = clampi(lz, 0, _nn - 1)
	if k <= 1:
		var i := (lz * _nn + lx) * 2
		return Vector2(_minmax[i], _minmax[i + 1])
	# coarse nodes: sample a few leaves (exact enough for LOD selection)
	var lo := 1e9
	var hi := -1e9
	var st := maxi(1, k / 4)
	for zz in range(lz, mini(lz + k, _nn), st):
		for xx in range(lx, mini(lx + k, _nn), st):
			var i := (zz * _nn + xx) * 2
			lo = minf(lo, _minmax[i])
			hi = maxf(hi, _minmax[i + 1])
	return Vector2(lo - 30.0, hi + 30.0)


func _dist2(x: float, z: float, s: float, y: Vector2) -> float:
	var dx := maxf(maxf(x - _cam.x, _cam.x - (x + s)), 0.0)
	var dz := maxf(maxf(z - _cam.z, _cam.z - (z + s)), 0.0)
	var dy := maxf(maxf(y.x - _cam.y, _cam.y - y.y), 0.0)
	return dx * dx + dy * dy + dz * dz


func _visible(x: float, z: float, s: float, y: Vector2) -> bool:
	for p in _planes:
		# the box corner furthest along the plane's normal (planes face out)
		var c := Vector3(x if p.normal.x > 0.0 else x + s, y.x if p.normal.y > 0.0 else y.y, z if p.normal.z > 0.0 else z + s)
		if p.distance_to(c) > 0.0:
			return false
	return true


## CDLOD selection. Returns false if the node is beyond its LOD range (the
## parent then draws that area itself).
func _select(x: float, z: float, s: float, lod: int, tx: int, tz: int) -> bool:
	var y := _node_y(x, z, s, tx, tz)
	var r: float = _ranges[lod] * lods
	if _dist2(x, z, s, y) > r * r:
		return false
	if not _visible(x, z, s, y):
		return true
	if lod == 0:
		_add(x, z, s, 0)
		return true
	var rc: float = _ranges[lod - 1] * lods
	if _dist2(x, z, s, y) > rc * rc:
		_add(x, z, s, lod)
		return true
	var h := s * 0.5
	for c in 4:
		var cx := x + (c % 2) * h
		var cz := z + (c / 2) * h
		if not _select(cx, cz, h, lod - 1, tx, tz):
			# this quarter is drawn by this node: its own (coarser) spacing,
			# the mesh at the child's density fully collapsed onto it
			_add(cx, cz, h, lod - 1, true)
	return true


func _add(x: float, z: float, s: float, mesh_lod: int, collapse := false) -> void:
	if _n >= MAX:
		return
	var o := _n * 16
	# Transform3D rows (basis x scale), then the custom data
	_buf[o + 0] = s
	_buf[o + 1] = 0.0
	_buf[o + 2] = 0.0
	_buf[o + 3] = x
	_buf[o + 4] = 0.0
	_buf[o + 5] = 1.0
	_buf[o + 6] = 0.0
	_buf[o + 7] = 0.0
	_buf[o + 8] = 0.0
	_buf[o + 9] = 0.0
	_buf[o + 10] = s
	_buf[o + 11] = z
	_buf[o + 12] = float(mesh_lod)
	_buf[o + 13] = 1.0 if collapse else 0.0
	_buf[o + 14] = 0.0
	_buf[o + 15] = 0.0
	_n += 1
