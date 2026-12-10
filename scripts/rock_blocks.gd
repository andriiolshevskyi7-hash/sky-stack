class_name RockBlocks
extends Node3D
## The broken rock of the Valdmark mountains, close up (PROMPT_MOUNTAINS,
## variant 2): angular blocks of stone standing out of the steep ground of
## the detail, over the heightmap's own blocks and ledges, so the
## cliffs get real overhangs, undercuts and jumbled edges the heightmap
## cannot hold. One prism mesh (six sides, a break half way up, a tilted
## top) shaped anew for every block in the vertex shader from its seed
## (shaders/rock_block.gdshader), so all blocks differ and a tile is one
## draw call. Placed the same way every time (hashes of the ground
## position), partly sunk into the slope; only below the high peaks.
## Tiles of TILE metres worked out on worker threads, a few at a time, shown
## within NEAR (beyond it a block is a pixel or two and the ground's own
## texture stands for it); tiles past DROP are freed again.

const TILE := 512.0
const SPACING := 40.0 # metres between block spots (jittered grid)
const KEEP := 0.55
const NEAR := 2000.0
const DROP := NEAR + 2.0 * TILE
const TOP_H := 1700.0 # no blocks above (the peaks keep their clean faces)
# (the stamps' trial: blocks on its steep rocky faces right up the high
# mountains - they give the stone its broken, chipped look)
const TRIAL_TOP_H := 3200.0
const TRIAL_KEEP := 0.75 # (denser there)
const TRIAL_SCALE := 1.8 # (and bigger: the stamps' faces are huge)
const SIDES := 6
const MAX_JOBS := 3

var mw: MountainWorld
var area := Rect2()
var tiles := {} # Vector2i -> {"mi": MultiMeshInstance3D or null, "y": float, "n": int}
var _jobs := {} # Vector2i -> task id
var _done := {} # Vector2i -> [buffer, count, mean y] (filled by the workers)
var _mutex := Mutex.new()
var mesh: ArrayMesh
var mat: ShaderMaterial
var total := 0
var shown_n := 0
var _frame := 0


func setup(p_mw: MountainWorld, p_area: Rect2) -> void:
	mw = p_mw
	_clear()
	area = p_area
	if area.size == Vector2.ZERO:
		return
	if mesh == null:
		mesh = make_block_mesh()
		mat = ShaderMaterial.new()
		mat.shader = preload("res://shaders/rock_block.gdshader")
		mat.set_shader_parameter("tex_cliff", MountainWorld.pixel_texture(MountainWorld.TEXTURES["tex_cliff"]))
		mat.set_shader_parameter("tex_snow", MountainWorld.pixel_texture(MountainWorld.TEXTURES["tex_snow"]))
	mw.set_detail_params(mat)
	mat.set_shader_parameter("hmap", mw.height_tex)
	mat.set_shader_parameter("size", mw.size)
	mat.set_shader_parameter("style_trial", MountainWorld.STYLE_TRIAL if mw.valdmark else Vector4.ZERO)


func _clear() -> void:
	for k in _jobs:
		WorkerThreadPool.wait_for_task_completion(_jobs[k])
	_jobs.clear()
	_done.clear()
	for k in tiles:
		if tiles[k]["mi"] != null:
			tiles[k]["mi"].queue_free()
	tiles.clear()
	total = 0


func _exit_tree() -> void:
	for k in _jobs:
		WorkerThreadPool.wait_for_task_completion(_jobs[k])
	_jobs.clear()


static func _h(x: int, z: int, s: int) -> float:
	var n := (x * 73856093) ^ (z * 19349663) ^ (s * 83492791)
	n = (n ^ (n >> 13)) * 1274126177
	n = n ^ (n >> 16)
	return float(n & 0xffffff) / 16777216.0


func _make_tile(key: Vector2i) -> void:
	var o := Vector2(key) * TILE
	var g0 := Vector2i(floori(o.x / SPACING), floori(o.y / SPACING))
	var g1 := Vector2i(floori((o.x + TILE) / SPACING), floori((o.y + TILE) / SPACING))
	var buf := PackedFloat32Array()
	var tc := Vector2(MountainWorld.STYLE_TRIAL.x, MountainWorld.STYLE_TRIAL.y)
	var trial := mw.valdmark
	var count := 0
	var ysum := 0.0
	for gz in range(g0.y, g1.y):
		for gx in range(g0.x, g1.x):
			var x := (gx + 0.1 + 0.8 * _h(gx, gz, 11)) * SPACING
			var z := (gz + 0.1 + 0.8 * _h(gx, gz, 12)) * SPACING
			var tri := trial and Vector2(x, z).distance_to(tc) < MountainWorld.STYLE_TRIAL.z
			if _h(gx, gz, 13) > (TRIAL_KEEP if tri else KEEP):
				continue
			if not area.has_point(Vector2(x, z)):
				continue
			var y := mw.height(x, z)
			if y > (TRIAL_TOP_H if tri else TOP_H) - 120.0 * _h(gx, gz, 14):
				continue
			# only on the steep rock
			var sx := (mw.height(x + 10.0, z) - mw.height(x - 10.0, z)) / 20.0
			var sz := (mw.height(x, z + 10.0) - mw.height(x, z - 10.0)) / 20.0
			var sl := sqrt(sx * sx + sz * sz)
			if sl < (0.85 if tri else 1.0) or sl > 8.0:
				continue
			var w := (14.0 + 24.0 * pow(_h(gx, gz, 15), 1.5)) * (TRIAL_SCALE if tri else 1.0)
			var hgt := w * (0.6 + 0.6 * _h(gx, gz, 16))
			var yaw := _h(gx, gz, 17) * TAU
			var tilt_ax := Vector3(cos(yaw * 1.7), 0.0, sin(yaw * 1.7))
			var b := Basis(tilt_ax, (_h(gx, gz, 18) - 0.5) * 0.3) * Basis(Vector3.UP, yaw)
			b = b.scaled_local(Vector3(w, hgt, w * (0.7 + 0.5 * _h(gx, gz, 19))))
			# sunk into the slope: the uphill side buried, the downhill one
			# standing out
			var py := y - hgt * (0.3 + 0.3 * _h(gx, gz, 20))
			buf.append_array([b.x.x, b.y.x, b.z.x, x, b.x.y, b.y.y, b.z.y, py, b.x.z, b.y.z, b.z.z, z,
				_h(gx, gz, 21) * 97.0, _h(gx, gz, 22), 0.0, 0.0])
			count += 1
			ysum += y
	_mutex.lock()
	var c := o + Vector2.ONE * TILE * 0.5
	_done[key] = [buf, count, ysum / count if count > 0 else mw.height(c.x, c.y)]
	_mutex.unlock()


func _tile_node(buf: PackedFloat32Array, count: int) -> MultiMeshInstance3D:
	if count == 0:
		return null
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = count
	mm.buffer = buf
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	add_child(mi)
	return mi


func _process(_delta: float) -> void:
	if area.size == Vector2.ZERO or not is_visible_in_tree():
		shown_n = 0
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var cp := cam.global_position
	_mutex.lock()
	var ready := _done.duplicate()
	_done.clear()
	_mutex.unlock()
	for key: Vector2i in ready:
		WorkerThreadPool.wait_for_task_completion(_jobs[key])
		_jobs.erase(key)
		var r: Array = ready[key]
		tiles[key] = {"mi": _tile_node(r[0], r[1]), "y": r[2], "n": r[1]}
		total += int(r[1])
	# (the tiles round the eye looked over every few frames, or at once when
	# new ones came in)
	_frame += 1
	if _frame % 4 != 0 and ready.is_empty():
		return
	shown_n = 0
	var drop := []
	for key: Vector2i in tiles:
		var t: Dictionary = tiles[key]
		var d := _dist(Rect2(Vector2(key) * TILE, Vector2.ONE * TILE), cp, t["y"])
		if d > DROP:
			drop.append(key)
		elif t["mi"] != null:
			t["mi"].visible = d < NEAR
			if d < NEAR:
				shown_n += int(t["n"])
	for key: Vector2i in drop:
		if tiles[key]["mi"] != null:
			tiles[key]["mi"].queue_free()
		total -= int(tiles[key]["n"])
		tiles.erase(key)
	if _jobs.size() >= MAX_JOBS:
		return
	var reach := NEAR + TILE * 0.5
	var k0 := Vector2i(floori((cp.x - reach) / TILE), floori((cp.z - reach) / TILE))
	var k1 := Vector2i(floori((cp.x + reach) / TILE), floori((cp.z + reach) / TILE))
	var best := []
	for kz in range(k0.y, k1.y + 1):
		for kx in range(k0.x, k1.x + 1):
			var key := Vector2i(kx, kz)
			if tiles.has(key) or _jobs.has(key):
				continue
			var rect := Rect2(Vector2(key) * TILE, Vector2.ONE * TILE)
			if not rect.intersects(area):
				continue
			# (blocks stand on the slopes only: the tile's ground taken as at
			# most TOP_H, so a tile seen from above is not put off)
			var d := _dist(rect, cp, minf(cp.y, TOP_H))
			if d < reach:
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


## Blocks in view now.
func shown() -> int:
	return shown_n


## The block: a six-sided prism from y -0.4 (buried) to 1 (its top), a
## ring half way up where its faces break, a bevel ring under the top
## (chamfered edges), a cap. 42 triangles. COLOR.r: the corner (0..5)/8,
## COLOR.g: the ring (0 base, 0.5 middle, 0.75 bevel, 1 top), COLOR.b: 1 on
## the cap's centre. The shader moves every corner by the block's seed.
static func make_block_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := [[-0.4, 0.0], [0.45, 0.5], [0.85, 0.75], [1.0, 1.0]]
	var pt := func(k: int, ri: int) -> Array:
		var a := TAU * float(k % SIDES) / SIDES
		var y: float = rings[ri][0]
		return [Vector3(cos(a) * 0.5, y, sin(a) * 0.5), Color(float(k % SIDES) / 8.0, rings[ri][1], 0.0)]
	for k in SIDES:
		for ri in 3:
			var q := [pt.call(k, ri), pt.call(k + 1, ri), pt.call(k + 1, ri + 1), pt.call(k, ri + 1)]
			for idx: int in [0, 2, 1, 0, 3, 2]:
				st.set_color(q[idx][1])
				st.add_vertex(q[idx][0])
	# the cap
	for k in SIDES:
		var c := [Vector3(0.0, 1.0, 0.0), Color(0.0, 1.0, 1.0)]
		for v: Array in [c, pt.call(k + 1, 3), pt.call(k, 3)]:
			st.set_color(v[1])
			st.add_vertex(v[0])
	st.generate_normals()
	return st.commit()
