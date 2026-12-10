class_name RockField
extends Node3D
## The artist's rock kit (RockKit, rock_kit_01.png) stood over the ground
## of the stamps' mountain trial (MountainWorld.STYLE_TRIAL):
##   walls and corners - on the steep faces, facing down the slope, their
##     backs sunk into it, overlapping, turned and scaled, so they build
##     cliffs without a repeat to be seen (corners on the convex spurs);
##   teeth - on the crests and peaks;
##   boulders, slabs and rubble - on the slopes, at the foot of the walls,
##     on the sea shore and here and there on the flats (near only).
## Placed the same way every time (hashes of the ground position), in tiles
## worked out on worker threads. Three levels of detail by the tile's
## distance: LOD 0 and 1 a MultiMesh a kind, LOD 2 (far) all of a tile's
## rocks merged into one mesh (one draw call a tile).

const TILE := 512.0
const NEAR0 := 350.0
const NEAR1 := 750.0
const FAR := 3500.0
const DROP := FAR + TILE
const MAX_JOBS := 3
## the placement grids (metres between spots, jittered)
const WALL_STEP := 70.0
const TOOTH_STEP := 40.0
const STONE_STEP := 45.0

var mw: MountainWorld
var centre := Vector2.ZERO
var radius := 0.0
var tiles := {} # Vector2i -> {"n": Array[MultiMeshInstance3D] (lod 0, 1 per kind), "far": MeshInstance3D, "y": float, "c": int}
var _jobs := {}
var _done := {}
var _mutex := Mutex.new()
var meshes := {} # kind -> [lod0, lod1]
var far_v := {} # kind -> PackedVector3Array (lod 2 vertices)
var far_uv := {}
var mats := {} # kind -> ShaderMaterial
var far_mat: ShaderMaterial
var total := 0
var shown_n := 0
var tris := 0
var _frame := 0


func setup(p_mw: MountainWorld) -> void:
	mw = p_mw
	_clear()
	if not mw.valdmark:
		return
	centre = Vector2(MountainWorld.STYLE_TRIAL.x, MountainWorld.STYLE_TRIAL.y)
	radius = MountainWorld.STYLE_TRIAL.z
	var shader := preload("res://shaders/rock_kit.gdshader")
	var cliff := MountainWorld.pixel_texture(MountainWorld.TEXTURES["tex_cliff"])
	var snow := MountainWorld.pixel_texture(MountainWorld.TEXTURES["tex_snow"])
	for k: String in RockKit.KINDS:
		meshes[k] = [RockKit.load_mesh(k, 0), RockKit.load_mesh(k, 1)]
		var m2 := RockKit.load_mesh(k, 2)
		var a := m2.surface_get_arrays(0)
		far_v[k] = a[Mesh.ARRAY_VERTEX]
		far_uv[k] = a[Mesh.ARRAY_TEX_UV]
		var mat := ShaderMaterial.new()
		mat.shader = shader
		mat.set_shader_parameter("tex_cliff", cliff)
		mat.set_shader_parameter("tex_snow", snow)
		mat.set_shader_parameter("lip_m", RockKit.lip(k))
		mw.set_detail_params(mat)
		mat.set_shader_parameter("hmap", mw.height_tex)
		mat.set_shader_parameter("size", mw.size)
		mats[k] = mat
	far_mat = mats["wall"].duplicate()
	far_mat.set_shader_parameter("lip_m", 0.6)
	far_mat.set_shader_parameter("relief_shadow", false)


func _clear() -> void:
	for k in _jobs:
		WorkerThreadPool.wait_for_task_completion(_jobs[k])
	_jobs.clear()
	_done.clear()
	for k in tiles:
		_free_tile(tiles[k])
	tiles.clear()
	total = 0


func _free_tile(t: Dictionary) -> void:
	for mi: Node in t["n"]:
		mi.queue_free()
	if t["far"] != null:
		t["far"].queue_free()


func _exit_tree() -> void:
	for k in _jobs:
		WorkerThreadPool.wait_for_task_completion(_jobs[k])
	_jobs.clear()


static func _h(x: int, z: int, s: int) -> float:
	var n := (x * 73856093) ^ (z * 19349663) ^ (s * 83492791)
	n = (n ^ (n >> 13)) * 1274126177
	n = n ^ (n >> 16)
	return float(n & 0xffffff) / 16777216.0


## The ground at (x, z): height, gradient (rise per metre), convexity over
## ~50 m (the neighbours' mean less the height: under 0 on a crest).
func _ground(x: float, z: float) -> Array:
	var h := mw.height(x, z)
	var e := 12.0
	var g := Vector2(mw.height(x + e, z) - mw.height(x - e, z), mw.height(x, z + e) - mw.height(x, z - e)) / (2.0 * e)
	var c := 50.0
	var lap := 0.25 * (mw.height(x + c, z) + mw.height(x - c, z) + mw.height(x, z + c) + mw.height(x, z - c)) - h
	return [h, g, lap]


func _xf(p: Vector3, yaw: float, sc: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * sc), p)


func _in(x: float, z: float) -> bool:
	return Vector2(x, z).distance_to(centre) < radius


func _make_tile(key: Vector2i) -> void:
	var o := Vector2(key) * TILE
	var out := {}
	for k: String in RockKit.KINDS:
		out[k] = []
	# walls and corners on the steep faces
	var s := WALL_STEP
	for gz in range(floori(o.y / s), floori((o.y + TILE) / s)):
		for gx in range(floori(o.x / s), floori((o.x + TILE) / s)):
			if _h(gx, gz, 1) > 0.78:
				continue
			var x := (gx + 0.1 + 0.8 * _h(gx, gz, 2)) * s
			var z := (gz + 0.1 + 0.8 * _h(gx, gz, 3)) * s
			if not _in(x, z):
				continue
			var gr: Array = _ground(x, z)
			var g: Vector2 = gr[1]
			var sl := g.length()
			if sl < 1.15 or gr[0] < 650.0:
				continue
			var fall := -g / sl
			var kind := "corner" if gr[2] < -7.0 and _h(gx, gz, 4) < 0.6 else "wall"
			# (the steeper the face, the bigger: the wall must stand out of it)
			var sc := lerpf(0.6, 1.1, _h(gx, gz, 5)) * clampf(0.7 + 0.35 * sl, 1.0, 1.8)
			var yaw := atan2(fall.x, fall.y) + (_h(gx, gz, 6) - 0.5) * 0.8
			var front := Vector2(x, z) + fall * 14.0 * sc
			var y := mw.height(front.x, front.y) - 4.0 * sc
			out[kind].append(_xf(Vector3(x, y, z), yaw, sc))
	# teeth on the crests and peaks
	s = TOOTH_STEP
	for gz in range(floori(o.y / s), floori((o.y + TILE) / s)):
		for gx in range(floori(o.x / s), floori((o.x + TILE) / s)):
			if _h(gx, gz, 11) > 0.55:
				continue
			var x := (gx + 0.1 + 0.8 * _h(gx, gz, 12)) * s
			var z := (gz + 0.1 + 0.8 * _h(gx, gz, 13)) * s
			if not _in(x, z):
				continue
			var gr: Array = _ground(x, z)
			if gr[2] > -9.0 or gr[0] < 1200.0:
				continue
			var sc := lerpf(0.7, 1.5, _h(gx, gz, 14))
			out["tooth"].append(_xf(Vector3(x, gr[0] - 3.0 * sc, z), _h(gx, gz, 15) * TAU, sc))
	# boulders, slabs and rubble
	s = STONE_STEP
	for gz in range(floori(o.y / s), floori((o.y + TILE) / s)):
		for gx in range(floori(o.x / s), floori((o.x + TILE) / s)):
			var x := (gx + 0.1 + 0.8 * _h(gx, gz, 22)) * s
			var z := (gz + 0.1 + 0.8 * _h(gx, gz, 23)) * s
			if not _in(x, z):
				continue
			var gr: Array = _ground(x, z)
			var hh: float = gr[0]
			var g: Vector2 = gr[1]
			var sl := g.length()
			if hh < 0.5 or sl > 1.0:
				continue
			var keep := 0.0
			if hh < 12.0:
				keep = 0.35 # the sea shore
			elif sl < 0.12:
				keep = 0.04 # the flats
			elif sl > 0.25:
				keep = 0.16
				# (at the foot of a wall: more of them)
				var up := Vector2(x, z) + g / maxf(sl, 1e-4) * 45.0
				var gu: Array = _ground(up.x, up.y)
				if (gu[1] as Vector2).length() > 0.95:
					keep = 0.5
			if _h(gx, gz, 21) > keep:
				continue
			var r := _h(gx, gz, 24)
			var kind := "boulder" if r < 0.35 else ("slab" if r < 0.6 else "debris")
			var sc := lerpf(0.6, 1.4, _h(gx, gz, 25))
			out[kind].append(_xf(Vector3(x, hh - 0.8 * sc, z), _h(gx, gz, 26) * TAU, sc))
	# the far mesh: all of the tile's rocks merged (tile-local)
	var tc := o + Vector2.ONE * TILE * 0.5
	var ty := mw.height(tc.x, tc.y)
	var fv := PackedVector3Array()
	var fuv := PackedVector2Array()
	var count := 0
	var ysum := 0.0
	for k: String in ["wall", "corner", "tooth"]:
		# (the small rocks not far off: under a pixel or two there)
		var vv: PackedVector3Array = far_v[k]
		var uu: PackedVector2Array = far_uv[k]
		for xf: Transform3D in out[k]:
			count += 1
			ysum += xf.origin.y
			var lx := Transform3D(xf.basis, xf.origin - Vector3(tc.x, ty, tc.y))
			var sy := xf.basis.get_scale().y
			for i in vv.size():
				fv.append(lx * vv[i])
				# (the lip's top edge in the tile's own heights)
				fuv.append(Vector2(uu[i].x * sy + lx.origin.y, uu[i].y))
	_mutex.lock()
	_done[key] = [out, fv, fuv, count, ysum / count if count > 0 else ty, Vector3(tc.x, ty, tc.y)]
	_mutex.unlock()


func _tile_nodes(r: Array) -> Dictionary:
	var out: Dictionary = r[0]
	var n: Array[Node] = []
	var c := 0
	for k: String in RockKit.KINDS:
		var xs: Array = out[k]
		if xs.is_empty():
			continue
		c += xs.size()
		for l in 2:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = meshes[k][l]
			mm.instance_count = xs.size()
			for i in xs.size():
				mm.set_instance_transform(i, xs[i])
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			mi.material_override = mats[k]
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visible = false
			mi.set_meta("lod", l)
			mi.set_meta("tris", xs.size() * meshes[k][l].surface_get_array_len(0) / 3)
			add_child(mi)
			n.append(mi)
	var far: MeshInstance3D = null
	var fv: PackedVector3Array = r[1]
	if fv.size() > 0:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = fv
		arr[Mesh.ARRAY_TEX_UV] = r[2]
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		far = MeshInstance3D.new()
		far.mesh = am
		far.material_override = far_mat
		far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		far.position = r[5]
		far.visible = false
		far.set_meta("tris", fv.size() / 3)
		add_child(far)
	return {"n": n, "far": far, "y": r[4], "c": c}


func _process(_delta: float) -> void:
	if radius <= 0.0 or not is_visible_in_tree():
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
		tiles[key] = _tile_nodes(ready[key])
		total += int(tiles[key]["c"])
	_frame += 1
	if _frame % 4 != 0 and ready.is_empty():
		return
	shown_n = 0
	tris = 0
	var drop := []
	for key: Vector2i in tiles:
		var t: Dictionary = tiles[key]
		var d := RockBlocks._dist(Rect2(Vector2(key) * TILE, Vector2.ONE * TILE), cp, t["y"])
		if d > DROP:
			drop.append(key)
			continue
		var lod := 0 if d < NEAR0 else (1 if d < NEAR1 else (2 if d < FAR else 3))
		for mi: Node in t["n"]:
			var on: bool = int(mi.get_meta("lod")) == lod
			mi.visible = on
			if on:
				tris += int(mi.get_meta("tris"))
		if t["far"] != null:
			t["far"].visible = lod == 2
			if lod == 2:
				tris += int(t["far"].get_meta("tris"))
		if lod < 3:
			shown_n += int(t["c"])
	for key: Vector2i in drop:
		_free_tile(tiles[key])
		total -= int(tiles[key]["c"])
		tiles.erase(key)
	if _jobs.size() >= MAX_JOBS:
		return
	var reach := FAR + TILE * 0.5
	var k0 := Vector2i(floori((cp.x - reach) / TILE), floori((cp.z - reach) / TILE))
	var k1 := Vector2i(floori((cp.x + reach) / TILE), floori((cp.z + reach) / TILE))
	var best := []
	for kz in range(k0.y, k1.y + 1):
		for kx in range(k0.x, k1.x + 1):
			var key := Vector2i(kx, kz)
			if tiles.has(key) or _jobs.has(key):
				continue
			var rect := Rect2(Vector2(key) * TILE, Vector2.ONE * TILE)
			var q := Vector2(clampf(centre.x, rect.position.x, rect.end.x), clampf(centre.y, rect.position.y, rect.end.y))
			if q.distance_to(centre) > radius:
				continue
			var d := RockBlocks._dist(rect, cp, minf(cp.y, 2500.0))
			if d < reach:
				best.append([d, key])
	best.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for e: Array in best:
		if _jobs.size() >= MAX_JOBS:
			break
		var key: Vector2i = e[1]
		_jobs[key] = WorkerThreadPool.add_task(_make_tile.bind(key))
