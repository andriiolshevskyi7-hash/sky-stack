class_name FirForest
extends Node3D
## The fir woods of the Valdmark map (PROMPT_MAP_STYLE): single trees in
## the detail's groves (MountainWorld.VALDMARK_GROVES: small woods
## with a crisp edge, snow between them), placed the same way every time
## (hashes of the ground position), in tiles of TILE metres. All of them are
## low-poly 3D firs as on zone_01 / zone_06: six ragged tiers with the
## user's needles texture and snow on their tops (shaders/fir.gdshader), 64
## triangles each (28 past FAR_LOD: three tiers), big (29..39 m) so that
## they read as trees in the pixel view, as on the concepts. There is no distance where they end: once a fir
## is under a few pixels the terrain shader lays the grove's average tone
## under it, so the woods fade into a patch of colour instead of ending in
## a circle. Tiles are worked out on worker threads, a few at a time, over
## the whole battle area (`area`), and freed again past DROP.

const TILE := 512.0
const SPACING := 22.0 # metres between tree spots (jittered grid)
const KEEP := 0.36
const MOUNTAIN_KEEP := 0.58 # denser stands inside the existing mountain groves
const NEAR := 6000.0 # (past it a fir is a few pixels: the ground shows the grove texture)
const TREE_H := 34.0 # height of a fir at scale 1
const MAX_JOBS := 4
const FAR_LOD := 1100.0 # metres: past it a tile's firs take the cheap mesh
const RANGES := [3800.0, 4900.0, NEAR] # also passed to the terrain for its grove blend

var mw: MountainWorld
var area := Rect2()
var tiles := {} # Vector2i -> {"mi": MultiMeshInstance3D, "n": int, "y": float}
var _jobs := {} # Vector2i -> task id
var _done := {} # Vector2i -> [buffer, count, mean y] (filled by the workers)
var _mutex := Mutex.new()
var fir_mesh: ArrayMesh
var coastal_fir: ArrayMesh
var fir_distant: ArrayMesh
var fir_far: ArrayMesh # (fewer tiers and teeth, beyond FAR_LOD)
var painted := false
var _painted_mesh := QuadMesh.new()
var _painted_mat: ShaderMaterial
var fir_mat: ShaderMaterial
## Firs drawn this frame (debug readout).
var shown_n := 0
var _frame := 0
var _last_radius := 0.0


func setup(p_mw: MountainWorld, p_area: Rect2) -> void:
	_last_radius = 0.0
	mw = p_mw
	_clear()
	area = p_area
	if area.size == Vector2.ZERO or mw.groves.is_empty():
		area = Rect2()
		return
	if fir_mesh == null:
		fir_mesh = make_fir_mesh(6, 5)
		coastal_fir = make_fir_mesh(8, 8, true)
		fir_far = make_fir_mesh(3, 3)
		fir_distant = make_fir_mesh(2, 2)
		fir_mat = ShaderMaterial.new()
		fir_mat.shader = preload("res://shaders/fir.gdshader")
		fir_mat.set_shader_parameter("tex_needles", MountainWorld.pixel_texture("res://assets/terrain/tex/tex_fir_needles.png"))
	# the valley haze over the firs too
	mw.set_detail_params(fir_mat)


func _clear() -> void:
	for k in _jobs:
		WorkerThreadPool.wait_for_task_completion(_jobs[k])
	_jobs.clear()
	_done.clear()
	for k in tiles:
		if tiles[k]["mi"] != null:
			tiles[k]["mi"].queue_free()
	tiles.clear()


func _exit_tree() -> void:
	for k in _jobs:
		WorkerThreadPool.wait_for_task_completion(_jobs[k])
	_jobs.clear()


## Grove 0..1 at a world point (bilinear); a tree stands where it is over
## 0.5.
func density(x: float, z: float) -> float:
	# Clear only the arches, stream and runway approaches at painted sites.
	if absf(x-21760.) < 350. and absf(z+5120.) < 450.:
		var dz := z+5120.
		if absf(dz)<24.:
			return 0.
		if dz<325. and absf(x-21760.-100.*smoothstep(-36.,277.,-dz))<20.:
			return 0.
	if absf(z+8960.)<322. and (absf(x-1280.)<525. or absf(x-14080.)<550.):
		return 0.
	if absf(x-23040.)<460. and absf(z-16640.)<320.:
		return 0.
	if absf(x-7680.)<425. and absf(z+13440.)<440.:
		return 0.
	if x>7070. and x<8490. and absf(z-22350.-53.*sin((x-7680.)*.007)-.096*(x-7680.))<32.:
		return 0.
	if absf(x-4300.) < 115. and absf(z-10240.)<410.:
		return 0.
	if absf(z-830.)<1080. and (absf(x-28800.)<36. or absf(x-30310.)<22. or absf(x-28605.)<46.):
		return 0.
	if absf(x-3200) < 1030 and absf(z-10240) < 975:
		return 0.0
	var port := Vector2(x + 10240.0, z - 5120.0)
	if port.x > 69.0 and port.x < 560.0 and port.y > 364.0 and port.y < 720.0:
		return 1.0 if mw.height(x,z) > 94.0 else 0.0
	if port.x > 510.0 and port.x < 3080.0 and absf(port.y + 1220.0) < 1840.0:
		if port.x < 745.0 and (absf(port.y+1270.0) < 38.0 or absf(port.y+1440.0) < 32.0):
			return 0.0
		if absf(port.x-1300.0) < 42.0 and absf(port.y+1160.0) < 520.0:
			return 0.0
		if absf(port.x-950.0) < 225.0 and absf(port.y+1110.0) < 445.0:
			return 0.0
		if port.y < -540.0 and port.x < 754.0 and mw.height(x,z) > 105.0:
			return 0.9
		if port.x < 1140.0 and port.y > -1300.0 and port.y < -540.0:
			return 0.0
		if port.x > 920.0 and mw.height(x,z) < 680.0 and sin(x*0.017) + cos(z*0.013) > -0.5:
			return 0.85
	return mw.grove(x, z)


static func _h(x: int, z: int, s: int) -> float:
	var n := (x * 73856093) ^ (z * 19349663) ^ (s * 83492791)
	n = (n ^ (n >> 13)) * 1274126177
	n = n ^ (n >> 16)
	return float(n & 0xffffff) / 16777216.0


## The trees of one tile: MultiMesh buffer (transform + custom data).
func _make_tile(key: Vector2i) -> void:
	var o := Vector2(key) * TILE
	# the grid spots whose cell starts in this tile (no gaps, no doubles)
	var g0 := Vector2i(floori(o.x / SPACING), floori(o.y / SPACING))
	var g1 := Vector2i(floori((o.x + TILE) / SPACING), floori((o.y + TILE) / SPACING))
	var buf := PackedFloat32Array()
	var count := 0
	var ysum := 0.0
	for gz in range(g0.y, g1.y):
		for gx in range(g0.x, g1.x):
			var x := (gx + 0.15 + 0.7 * _h(gx, gz, 1)) * SPACING
			var z := (gz + 0.15 + 0.7 * _h(gx, gz, 2)) * SPACING
			if not area.has_point(Vector2(x, z)):
				continue
			# Fade into the original spacing before the central valley.
			var alpine := smoothstep(12800.0, 18000.0, absf(z))
			if x > -10171.0 and x < -9680.0 and z > 5484.0 and z < 5840.0:
				alpine = 1.0
			if _h(gx, gz, 3) > lerpf(KEEP, MOUNTAIN_KEEP, alpine) or density(x, z) < 0.5:
				continue
			var y := mw.height(x, z)
			# not on steep ground
			var sx := mw.height(x + 8.0, z) - mw.height(x - 8.0, z)
			var sz := mw.height(x, z + 8.0) - mw.height(x, z - 8.0)
			if sx * sx + sz * sz > 16.0 * 16.0 * 0.85:
				continue
			var s := 1.0 + (0.3 + 0.32 * alpine) * (_h(gx, gz, 4) - 0.5)
			var a := _h(gx, gz, 5) * TAU
			var b := Basis(Vector3.UP, a).scaled(Vector3.ONE * s)
			buf.append_array([b.x.x, b.y.x, b.z.x, x, b.x.y, b.y.y, b.z.y, y - 1.0, b.x.z, b.y.z, b.z.z, z,
				_h(gx, gz, 6), _h(gx, gz, 7), s, 0.0])
			count += 1
			ysum += y
	_mutex.lock()
	var c := o + Vector2.ONE * TILE * 0.5
	_done[key] = [buf, count, ysum / count if count > 0 else mw.height(c.x, c.y)]
	_mutex.unlock()


func _process(_delta: float) -> void:
	if area.size == Vector2.ZERO or not is_visible_in_tree():
		shown_n = 0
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
	# (the tiles round the eye looked over every few frames, or at once when
	# new ones came in)
	_frame += 1
	if _frame % 4 != 0 and ready.is_empty():
		return
	var quality := clampi(int(get_node("/root/Save").settings.get("quality", 2)), 0, 2)
	var radius: float = RANGES[quality]
	if radius != _last_radius:
		mw.tmat.set_shader_parameter("tree_range", radius)
		_last_radius = radius
	var drop := []
	for key: Vector2i in tiles:
		var rr := Rect2(Vector2(key) * TILE, Vector2.ONE * TILE)
		var distance := _dist(rr, cp, tiles[key]["y"])
		# A retained tile can fall outside the scan after a quality change.
		if distance >= radius and tiles[key]["mi"] != null:
			tiles[key]["mi"].visible = false
		if distance > radius + 3.0 * TILE:
			drop.append(key)
	for key: Vector2i in drop:
		if tiles[key]["mi"] != null:
			tiles[key]["mi"].queue_free()
		tiles.erase(key)
	shown_n = 0
	# tiles to work out: the nearest missing ones within reach
	var reach := radius + TILE
	var k0 := Vector2i(floor((cp.x - reach) / TILE), floor((cp.z - reach) / TILE))
	var k1 := Vector2i(floor((cp.x + reach) / TILE), floor((cp.z + reach) / TILE))
	var best := []
	for kz in range(k0.y, k1.y + 1):
		for kx in range(k0.x, k1.x + 1):
			var key := Vector2i(kx, kz)
			var rect := Rect2(Vector2(key) * TILE, Vector2.ONE * TILE)
			if not rect.intersects(area):
				continue
			if tiles.has(key):
				var t: Dictionary = tiles[key]
				if t["mi"] == null:
					continue
				var d := _dist(rect, cp, t["y"])
				t["mi"].visible = d < radius
				if d >= radius:
					continue
				var alpine := smoothstep(12800.0, 18000.0, absf(rect.get_center().y))
				var lod_dist := (FAR_LOD - 230.0 * alpine) * (0.65 + 0.175 * quality)
				var want: Mesh = fir_mesh if d < lod_dist else fir_far
				if d < 550.0 and rect.intersects(Rect2(-10240, 5400, 640, 510)):
					want = coastal_fir
				if d > lerpf(radius, 1950.0, alpine) * (0.6 + 0.2 * quality):
					want = fir_distant
				if painted:
					if _painted_mat == null:
						_painted_mat = ShaderMaterial.new()
						_painted_mat.shader = preload("res://shaders/alpine_grove.gdshader")
						_painted_mat.set_shader_parameter("crowns",load("res://assets/style/alpine_trees.png"))
						_painted_mat.set_shader_parameter("forest_height",TREE_H)
					want = _painted_mesh
				if t["mi"].multimesh.mesh != want:
					t["mi"].material_override = _painted_mat if painted else fir_mat
					t["mi"].extra_cull_margin = 45.0 if painted else 0.0
					t["mi"].multimesh.mesh = want
				shown_n += int(t["n"])
			elif not _jobs.has(key) and _jobs.size() < MAX_JOBS:
				# Reject corners and tiles outside the nearest job slots
				# before doing the bilinear terrain height lookup.
				var flat := _dist(rect, cp, cp.y)
				var slots := MAX_JOBS - _jobs.size()
				if flat >= reach or (best.size() == slots and flat >= best[-1][0]):
					continue
				var centre := rect.get_center()
				var d := _dist(rect, cp, mw.height(centre.x, centre.y))
				if d >= reach:
					continue
				var index := best.size()
				while index > 0 and best[index-1][0] > d:
					index -= 1
				if index < slots:
					best.insert(index, [d, key])
					if best.size() > slots:
						best.pop_back()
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
	# Cache the negative result without allocating a render node or GPU resource.
	if count == 0:
		return {"mi": null, "n": 0, "y": y}
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = fir_far
	mm.instance_count = count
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

## A fir TREE_H tall, as on zone_01 and zone_06: `tiers` tiers, each wider
## than the one above, their rims star-shaped (`points` teeth, the teeth
## drooping) so the edges are ragged, a narrow sharp top, a short dark
## trunk. Flat shaded in the shader. UV: the needles texture round the tier
## (u) and down it (v, the tier's rows apart); COLOR.r 1 on the trunk,
## COLOR.g: 0 at a tier's tip .. 1 at its rim (snow lies on its upper part).
static func make_fir_mesh(tiers := 6, points := 5, coastal := false) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# At long range use two overlapping four-sided crowns. The lower
	# crown reaches the ground and replaces the separate trunk.
	var distant := tiers == 2
	var rim0 := 0.0 if distant else 0.12
	var step := ((0.48 if distant else 0.86) - rim0) / float(tiers - 1)
	for i in tiers:
		var f := float(i) / float(tiers - 1)
		var r := lerpf(0.36, 0.22 if distant else 0.085, f) * TREE_H
		var y0 := (rim0 + step * i) * TREE_H
		var tip_y := minf(y0 + (0.27 + 0.06 * f) * TREE_H, TREE_H) if i < tiers - 1 else TREE_H
		if distant and i == 0:
			tip_y = TREE_H * 0.8
		var tip := Vector3(0.0, tip_y, 0.0)
		var rot := float(i) * 0.63
		var n := points * 2
		for j in n:
			var pts := []
			for jj: int in [j, j + 1]:
				var a := rot + TAU * float(jj) / n
				var outer := distant or jj % 2 == 0
				var rr := r if outer else r * 0.68
				var yy := y0 - (0.035 * TREE_H if outer else 0.0)
				if coastal:
					var branch := _h(i, jj % n, 22)
					rr *= (0.78 + 0.35*branch) if outer else 0.63
					yy += (branch-0.5)*2.6
				pts.append([Vector3(cos(a) * rr, yy, sin(a) * rr), float(jj) / n])
			for v: Array in [[tip, (float(j) + 0.5) / n, 0.0], [pts[1][0], pts[1][1], 1.0], [pts[0][0], pts[0][1], 1.0]]:
				st.set_color(Color(0.0, v[2], 0.0))
				st.set_uv(Vector2(v[1] * 2.0, 0.18 * i + v[2] * 0.45))
				st.add_vertex(v[0])
	if distant:
		return st.commit()
	# the trunk: two crossed planes, short, under the lowest tier
	var tw := 0.03 * TREE_H
	var th := (rim0 + 0.04) * TREE_H
	for k in 2:
		var d := Vector3(tw, 0.0, 0.0) if k == 0 else Vector3(0.0, 0.0, tw)
		for v: Vector3 in [-d, d, d + Vector3(0, th, 0), -d, d + Vector3(0, th, 0), -d + Vector3(0, th, 0)]:
			st.set_color(Color(1.0, 0.5, 0.0))
			st.set_uv(Vector2.ZERO)
			st.add_vertex(v)
	return st.commit()
