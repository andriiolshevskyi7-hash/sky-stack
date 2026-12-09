class_name FirForest
extends Node3D
## The fir woods of the Valdmark map (PROMPT_MAP_STYLE): single trees from
## the baked density map (MountainWorld.VALDMARK_TREES), placed the same way
## every time (hashes of the ground position), in tiles of TILE metres:
##  - closer than NEAR: low-poly 3D firs, three tiers with snow on them
##    (shaders/fir.gdshader), 29 triangles each, big (16..30 m) so that they
##    read as trees in the pixel view, as on the concepts;
##  - beyond: the terrain shader paints the woods as a dark mass of crowns.
## (Sprites in between were tried: at 448 lines a fir 1.5 km off is a few
## pixels tall, and the sprites turned into noise; the 3D firs are cheap
## enough to go that far.)
## Tiles are worked out on worker threads, a few at a time. For now only in
## the style's trial area (`area`, the main base's valley).

const TILE := 512.0
const SPACING := 17.0 # metres between tree spots (jittered grid)
const NEAR := 1500.0 # (the terrain shader draws its woods beyond FOREST_NEAR, 1400)
const TREE_H := 22.0 # height of a fir at scale 1
const MAX_JOBS := 3

var mw: MountainWorld
var area := Rect2()
var tiles := {} # Vector2i -> {"mi": MultiMeshInstance3D, "n": int, "y": float}
var _jobs := {} # Vector2i -> task id
var _done := {} # Vector2i -> [buffer, count, mean y] (filled by the workers)
var _mutex := Mutex.new()
var _dens := PackedByteArray()
var _dn := 0
var fir_mesh: ArrayMesh
var fir_mat: ShaderMaterial
## Firs drawn this frame (debug readout).
var shown_n := 0


func setup(p_mw: MountainWorld, p_area: Rect2) -> void:
	mw = p_mw
	_clear()
	area = p_area
	if area.size == Vector2.ZERO or mw.trees_img == null:
		area = Rect2()
		return
	_dn = mw.trees_img.get_width()
	var img := mw.trees_img.duplicate() as Image
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_L8)
	_dens = img.get_data()
	if fir_mesh == null:
		fir_mesh = make_fir_mesh()
		fir_mat = ShaderMaterial.new()
		fir_mat.shader = preload("res://shaders/fir.gdshader")


func _clear() -> void:
	for k in _jobs:
		WorkerThreadPool.wait_for_task_completion(_jobs[k])
	_jobs.clear()
	_done.clear()
	for k in tiles:
		tiles[k]["mi"].queue_free()
	tiles.clear()


func _exit_tree() -> void:
	for k in _jobs:
		WorkerThreadPool.wait_for_task_completion(_jobs[k])
	_jobs.clear()


## Density 0..1 at a world point (bilinear over the baked map).
func density(x: float, z: float) -> float:
	var u := (x / mw.size + 0.5) * _dn - 0.5
	var v := (z / mw.size + 0.5) * _dn - 0.5
	var x0 := clampi(int(floor(u)), 0, _dn - 2)
	var y0 := clampi(int(floor(v)), 0, _dn - 2)
	var fx := clampf(u - x0, 0.0, 1.0)
	var fy := clampf(v - y0, 0.0, 1.0)
	var a := _dens[y0 * _dn + x0]
	var b := _dens[y0 * _dn + x0 + 1]
	var c := _dens[(y0 + 1) * _dn + x0]
	var d := _dens[(y0 + 1) * _dn + x0 + 1]
	return lerpf(lerpf(a, b, fx), lerpf(c, d, fx), fy) / 255.0


static func _h(x: int, z: int, s: int) -> float:
	var n := (x * 73856093) ^ (z * 19349663) ^ (s * 83492791)
	n = (n ^ (n >> 13)) * 1274126177
	n = n ^ (n >> 16)
	return float(n & 0xffffff) / 16777216.0


## The trees of one tile: MultiMesh buffer (transform + custom data).
func _make_tile(key: Vector2i) -> void:
	var o := Vector2(key) * TILE
	var n := int(TILE / SPACING)
	var buf := PackedFloat32Array()
	var count := 0
	var ysum := 0.0
	for j in n:
		for i in n:
			var gx := int(o.x / SPACING) + i
			var gz := int(o.y / SPACING) + j
			var x := (gx + 0.15 + 0.7 * _h(gx, gz, 1)) * SPACING
			var z := (gz + 0.15 + 0.7 * _h(gx, gz, 2)) * SPACING
			if not area.has_point(Vector2(x, z)):
				continue
			var d := density(x, z)
			if d <= 0.02 or _h(gx, gz, 3) > d * 1.1:
				continue
			var y := mw.height(x, z)
			# not on steep ground
			var sx := mw.height(x + 6.0, z) - mw.height(x - 6.0, z)
			var sz := mw.height(x, z + 6.0) - mw.height(x, z - 6.0)
			if sx * sx + sz * sz > 12.0 * 12.0 * 0.6:
				continue
			var s := 0.75 + 0.6 * _h(gx, gz, 4)
			var a := _h(gx, gz, 5) * TAU
			var b := Basis(Vector3.UP, a).scaled(Vector3.ONE * s)
			buf.append_array([b.x.x, b.y.x, b.z.x, x, b.x.y, b.y.y, b.z.y, y - 0.6, b.x.z, b.y.z, b.z.z, z,
				_h(gx, gz, 6), _h(gx, gz, 7), s, 0.0])
			count += 1
			ysum += y
	_mutex.lock()
	var c := o + Vector2.ONE * TILE * 0.5
	_done[key] = [buf, count, ysum / count if count > 0 else mw.height(c.x, c.y)]
	_mutex.unlock()


func _process(_delta: float) -> void:
	shown_n = 0
	if area.size == Vector2.ZERO or not is_visible_in_tree():
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var cp := cam.global_position
	# finished tiles -> MultiMeshes
	_mutex.lock()
	var ready := _done.duplicate()
	_done.clear()
	_mutex.unlock()
	for key: Vector2i in ready:
		WorkerThreadPool.wait_for_task_completion(_jobs[key])
		_jobs.erase(key)
		var r: Array = ready[key]
		tiles[key] = _tile_nodes(r[0], r[1], r[2])
	# tiles to work out: the nearest missing ones within NEAR
	var reach := NEAR + TILE
	var k0 := Vector2i(floor((cp.x - reach) / TILE), floor((cp.z - reach) / TILE))
	var k1 := Vector2i(floor((cp.x + reach) / TILE), floor((cp.z + reach) / TILE))
	var best := []
	for kz in range(k0.y, k1.y + 1):
		for kx in range(k0.x, k1.x + 1):
			var key := Vector2i(kx, kz)
			var rect := Rect2(Vector2(key) * TILE, Vector2.ONE * TILE)
			if not rect.intersects(area):
				continue
			var d := _dist(rect, cp, tiles[key]["y"] if tiles.has(key) else mw.height(rect.get_center().x, rect.get_center().y))
			if tiles.has(key):
				var t: Dictionary = tiles[key]
				t["mi"].visible = d < NEAR
				if d < NEAR:
					shown_n += int(t["n"])
			elif not _jobs.has(key) and d < reach:
				best.append([d, key])
	best.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for e: Array in best:
		if _jobs.size() >= MAX_JOBS:
			break
		var key: Vector2i = e[1]
		_jobs[key] = WorkerThreadPool.add_task(_make_tile.bind(key))


## Distance from the camera to a tile (its ground at height y).
static func _dist(rect: Rect2, cp: Vector3, y: float) -> float:
	var q := Vector2(clampf(cp.x, rect.position.x, rect.end.x), clampf(cp.z, rect.position.y, rect.end.y))
	return Vector3(q.x - cp.x, y - cp.y, q.y - cp.z).length()


func _tile_nodes(buf: PackedFloat32Array, count: int, y: float) -> Dictionary:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = fir_mesh
	mm.instance_count = count
	if count > 0:
		mm.buffer = buf
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = fir_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	add_child(mi)
	return {"mi": mi, "n": count, "y": y}


## Firs in view now.
func shown() -> int:
	return shown_n


# ------------------------------------------------------------ the fir

## A fir TREE_H tall: three tiers of seven-sided cones, flat shaded (one
## normal a face, so the light falls on it in facets), and a trunk.
## UV.x: 0 needles, 1 trunk; UV.y: 0 at a tier's tip .. 1 at its rim.
static func make_fir_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides := 7
	# tiers: rim radius, rim height, tip height (fraction of TREE_H)
	var tiers := [[0.33, 0.1, 0.55], [0.26, 0.36, 0.8], [0.17, 0.6, 1.0]]
	for t: Array in tiers:
		var r := float(t[0]) * TREE_H
		var y0 := float(t[1]) * TREE_H
		var tip := Vector3(0.0, float(t[2]) * TREE_H, 0.0)
		for i in sides:
			var a0 := TAU * i / sides
			var a1 := TAU * (i + 1) / sides
			var p0 := Vector3(cos(a0) * r, y0, sin(a0) * r)
			var p1 := Vector3(cos(a1) * r, y0, sin(a1) * r)
			var nrm := (p1 - tip).cross(p0 - tip).normalized()
			if nrm.y < 0.0:
				nrm = -nrm
			for v: Array in [[tip, 0.0], [p1, 1.0], [p0, 1.0]]:
				st.set_normal(nrm)
				st.set_uv(Vector2(0.0, v[1]))
				st.add_vertex(v[0])
	# the trunk: a square post under the lowest tier
	var tw := 0.025 * TREE_H
	var th := 0.16 * TREE_H
	for i in 4:
		var a0 := TAU * i / 4.0 + PI / 4.0
		var a1 := TAU * (i + 1) / 4.0 + PI / 4.0
		var p0 := Vector3(cos(a0) * tw, 0.0, sin(a0) * tw)
		var p1 := Vector3(cos(a1) * tw, 0.0, sin(a1) * tw)
		var nrm := Vector3(cos((a0 + a1) * 0.5), 0.0, sin((a0 + a1) * 0.5))
		for v: Vector3 in [p0, p1, p1 + Vector3(0, th, 0), p0, p1 + Vector3(0, th, 0), p0 + Vector3(0, th, 0)]:
			st.set_normal(nrm)
			st.set_uv(Vector2(1.0, 0.5))
			st.add_vertex(v)
	return st.commit()
