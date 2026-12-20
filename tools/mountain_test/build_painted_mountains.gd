extends SceneTree
## The painted mountains (scripts/painted_mountains.gd) from the light pack
## (assets/painted_mountains/src, not imported or exported: .gdignore):
## - each mountain's three LODs as the pack made them (LOD0..LOD2 nodes of
##   its glb), every vertex attribute kept, written as meshes; both UVs and
##   the four colour channels checked on the saved files;
## - each one's collision grid (the surface's top, rasterised);
## - the ground's patches round them all, in one bake: levelled under each
##   mountain, an uneven ring of foothills round each (those between two
##   run together), blended back into the map over PAD metres; the detail
##   faded there; groves none on the rock, on the foothills thinning
##   upwards; the farmland kept off the rock.
## godot --headless --path . --script res://tools/mountain_test/build_painted_mountains.gd
const DIR := "res://assets/painted_mountains/"
const PM := preload("res://scripts/painted_mountains.gd")
const GRID_CELL := 0.0175 # model units (~16 m)
const NONE := -1000.0

var _meta := {}
var _hi: Image

var _wide := {} # mesh -> [widened tops Image, origin (units), dists (units)]
var _box := {} # peak id -> its widened grid's world Rect2

func _init() -> void:
	var meshes := {}
	for spec: Dictionary in PM.SPECS:
		var mid := PM.spec_mesh(spec)
		meshes[mid] = minf(meshes.get(mid, 1e9), PM.spec_scale(spec))
	_meta = {"mesh": {}, "foot": {}}
	for mid: String in meshes:
		_mountain(mid, meshes[mid])
	for spec: Dictionary in PM.SPECS:
		_meta["foot"][spec["id"]] = 0.0
	_save_meta()
	var pm := PM.new()
	assert(pm.load_fields())
	# (the bake on the widened grids: the foothills reach out past the rock)
	for p in pm.peaks:
		var wd: Array = _wide[p.mesh]
		p.set_grid(wd[0], wd[1], GRID_CELL)
		p.dists = wd[2]
		var r := Rect2(p.to_world2(p.f_origin), Vector2.ZERO)
		for c in [Vector2(p.fw, 0), Vector2(0, p.fh), Vector2(p.fw, p.fh)]:
			r = r.expand(p.to_world2(p.f_origin + c * p.f_cell))
		_box[p.id] = r
		if not _hmax.has(p.mesh):
			var hm := 0.0
			for t in p.tops:
				hm = maxf(hm, t)
			_hmax[p.mesh] = hm
	_index(pm.peaks, Rect2(-50000.0, -50000.0, 100000.0, 100000.0))
	_pads(pm)
	pm.free()
	quit()


# ---------------------------------------------------------------- meshes

## One model: its LODs, and its collision grid (`sc` the smallest scale it
## is shown at: the widening reaches the pad's metres at every scale).
func _mountain(mesh_id: String, sc: float) -> void:
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	var err := doc.append_from_file(ProjectSettings.globalize_path(DIR + "src/%s_light.glb" % mesh_id), st)
	assert(err == OK)
	var by_name := {}
	for gn: GLTFNode in st.get_nodes():
		by_name[String(gn.resource_name if gn.resource_name != "" else gn.get_name())] = gn
	var all_v := PackedVector3Array()
	var all_i := PackedInt32Array()
	for k in 3:
		var gn: GLTFNode = by_name["LOD%d" % k]
		assert(gn.xform == Transform3D.IDENTITY)
		var im: ImporterMesh = (st.get_meshes()[gn.mesh] as GLTFMesh).mesh
		var a: Array = im.get_surface_arrays(0)
		# smooth normals (the pack has none) for the one sun's light over the
		# painted one (shaders/painted_mountain.gdshader, sun_shade)
		var stl := SurfaceTool.new()
		stl.create_from_arrays(a)
		stl.generate_normals()
		var mesh := stl.commit()
		ResourceSaver.save(mesh, DIR + "%s_lod%d.res" % [mesh_id, k])
		if k == 0:
			all_v = a[Mesh.ARRAY_VERTEX]
			all_i = a[Mesh.ARRAY_INDEX]
	# the check, on the saved files
	for k in 3:
		var m: ArrayMesh = load(DIR + "%s_lod%d.res" % [mesh_id, k])
		var a := m.surface_get_arrays(0)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
		var uv2: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
		var col: PackedColorArray = a[Mesh.ARRAY_COLOR]
		var mean := Vector4.ZERO
		for c in col:
			mean += Vector4(c.r, c.g, c.b, c.a)
		mean /= maxf(col.size(), 1)
		print("%s LOD%d: tris %d verts %d uv %d uv2 %d colour %d rgba mean (%.3f %.3f %.3f %.3f)" % [mesh_id, k,
			(a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3, v.size(), uv.size(), uv2.size(), col.size(),
			mean.x, mean.y, mean.z, mean.w])
		assert(uv.size() == v.size() and uv2.size() == v.size() and col.size() == v.size())
	_field(mesh_id, sc, all_v, all_i)


# ---------------------------------------------------------------- collision

## The top of the surface over a grid in model units (rasterised
## triangles; the cells a triangle grazes take its top): for the game only
## the rock's cells, for the bake widened by the pad's reach, with the
## distance out from the outline (chamfer).
func _field(id: String, sc: float, v: PackedVector3Array, idx: PackedInt32Array) -> void:
	var lo := Vector2(1e9, 1e9)
	var hi := Vector2(-1e9, -1e9)
	for p in v:
		lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.z))
		hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.z))
	var cell := GRID_CELL
	var m := int(ceil((PM.PAD + 150.0) / (cell * sc)))
	lo -= Vector2.ONE * m * cell
	var w := int(ceil((hi.x - lo.x) / cell)) + m + 1
	var h := int(ceil((hi.y - lo.y) / cell)) + m + 1
	var g := PackedFloat32Array()
	g.resize(w * h)
	g.fill(NONE)
	for t in range(0, idx.size(), 3):
		var a := v[idx[t]]
		var b := v[idx[t + 1]]
		var c := v[idx[t + 2]]
		var x0 := maxi(0, int(floor((minf(a.x, minf(b.x, c.x)) - lo.x) / cell)))
		var x1 := mini(w - 1, int(ceil((maxf(a.x, maxf(b.x, c.x)) - lo.x) / cell)))
		var z0 := maxi(0, int(floor((minf(a.z, minf(b.z, c.z)) - lo.y) / cell)))
		var z1 := mini(h - 1, int(ceil((maxf(a.z, maxf(b.z, c.z)) - lo.y) / cell)))
		var top := maxf(a.y, maxf(b.y, c.y))
		var d := (b.x - a.x) * (c.z - a.z) - (c.x - a.x) * (b.z - a.z)
		for zi in range(z0, z1 + 1):
			for xi in range(x0, x1 + 1):
				var px := lo.x + xi * cell
				var pz := lo.y + zi * cell
				var y := top
				if absf(d) > 1e-12:
					var w1 := ((px - a.x) * (c.z - a.z) - (c.x - a.x) * (pz - a.z)) / d
					var w2 := ((b.x - a.x) * (pz - a.z) - (px - a.x) * (b.z - a.z)) / d
					var w0 := 1.0 - w1 - w2
					if w0 < -0.6 or w1 < -0.6 or w2 < -0.6:
						continue
					if w0 >= 0.0 and w1 >= 0.0 and w2 >= 0.0:
						y = a.y * w0 + b.y * w1 + c.y * w2
				var i := zi * w + xi
				g[i] = maxf(g[i], y)
	var tops := PackedFloat32Array()
	var dist := PackedFloat32Array()
	tops.resize(w * h)
	dist.resize(w * h)
	var top_max := 0.0
	var c0 := Vector2i(w, h)
	var c1 := Vector2i(-1, -1)
	for i in w * h:
		tops[i] = g[i] if g[i] > NONE + 1.0 else -1000.0
		# (the outline: where the surface stands above the base; the skirt
		# under the ground is inside, but not the outline)
		dist[i] = 0.0 if g[i] >= 0.0 else 1e9
		top_max = maxf(top_max, tops[i])
		if tops[i] > -999.0:
			c0 = c0.min(Vector2i(i % w, i / w))
			c1 = c1.max(Vector2i(i % w, i / w))
	var d1 := cell
	var d2 := cell * sqrt(2.0)
	for z in range(1, h - 1):
		for x in range(1, w - 1):
			var i := z * w + x
			dist[i] = minf(dist[i], minf(minf(dist[i - 1] + d1, dist[i - w] + d1), minf(dist[i - w - 1] + d2, dist[i - w + 1] + d2)))
	for z in range(h - 2, 0, -1):
		for x in range(w - 2, 0, -1):
			var i := z * w + x
			dist[i] = minf(dist[i], minf(minf(dist[i + 1] + d1, dist[i + w] + d1), minf(dist[i + w + 1] + d2, dist[i + w - 1] + d2)))
	for i in w * h:
		dist[i] = minf(dist[i], 1e3)
	var wide := Image.create_from_data(w, h, false, Image.FORMAT_RF, tops.to_byte_array())
	_wide[id] = [wide, lo, dist]
	# the game's grid: only the rock's cells, a cell round them
	c0 = (c0 - Vector2i.ONE).max(Vector2i.ZERO)
	c1 = (c1 + Vector2i.ONE).min(Vector2i(w - 1, h - 1))
	var crop := wide.get_region(Rect2i(c0, c1 - c0 + Vector2i.ONE))
	ResourceSaver.save(crop, DIR + id + "_top.res")
	_meta["mesh"][id] = {"origin": [lo.x + c0.x * cell, lo.y + c0.y * cell], "cell": cell}
	print("%s collision grid %d x %d (widened %d x %d), %.4f units a cell, top %.3f units" % [id, crop.get_width(), crop.get_height(), w, h, cell, top_max])


func _save_meta() -> void:
	var f := FileAccess.open(DIR + "painted_mountains.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(_meta, "\t"))
	f.close()


# ---------------------------------------------------------------- ground

## The map's own height (coarse, nearest texel) at a world point.
func _map_h(w: Vector2) -> float:
	var hn := _hi.get_width()
	var u := clampi(int((w.x / 80000.0 + 0.5) * hn), 0, hn - 1)
	var v := clampi(int((w.y / 80000.0 + 0.5) * hn), 0, hn - 1)
	return _flatten(w, _hi.get_pixel(u, v).r)


## The foothills round one mountain: none now (the ring of hills round
## each read from above as a crater, a moat; the chains' lift makes the
## massif).
func _hill(_p, _s: Vector2, _w: Vector2) -> float:
	return 0.0


## The ground's new height at a world point: each mountain in turn
## levelling under itself and raising its foothills round it.
func _ground(pm, w: Vector2, t: float) -> float:
	var g := t + _lift(w)
	# (the feet of the near ones weighed together, the nearest outweighing
	# all at its outline: blended one after another, a mountain's own foot
	# met the others' blend at its outline in a step, a bank)
	var keep := 1.0
	var sw := 0.0
	var sf := 0.0
	var hills := 0.0
	var dmin := 1e9
	var near := [] # [sample, peak] of all the near ones
	var inside = null
	for p in _cands(w):
		if not _box[p.id].has_point(w):
			continue
		var s: Vector2 = p.sample(w.x, w.y)
		if s.x > -999.0:
			if inside == null:
				inside = [s, p]
			near.append([s, p])
			continue
		if s.y < PM.PAD:
			near.append([s, p])
			var k := 1.0 - smoothstep(0.0, PM.PAD, s.y)
			var wk := k / maxf(1.0 - k, 1e-4)
			sw += wk
			sf += wk * p.foot
			keep *= 1.0 - k
			hills += _hill(p, s, w)
			dmin = minf(dmin, s.y)
	if inside != null:
		var s: Vector2 = inside[0]
		var p = inside[1]
		g = p.foot if s.x < 60.0 else minf(maxf(g, p.foot - 40.0), p.foot + s.x - 60.0)
	else:
		if sw > 0.0:
			g = lerpf(g, sf / sw, 1.0 - keep)
		# (the others' foothills down to nothing at any mountain's outline,
		# where the ground must meet its foot)
		g += hills * smoothstep(0.0, 450.0, dmin)
	# (two mountains close, their feet at different heights: the ground
	# rises to the higher foot over the last 300 m, on both sides of the
	# lower one's outline alike, not a step where the outlines meet: the
	# lower one's skirt buried a little rather than the higher one's
	# floating on a bank)
	for e in near:
		var s2: Vector2 = e[0]
		var d := 0.0 if s2.x > -999.0 else s2.y
		if d < 300.0 and e[1].foot > g:
			g = lerpf(g, e[1].foot, 1.0 - smoothstep(0.0, 300.0, d))
	# (the water left as it was, the shore rising into the lift over 80 m:
	# a mountain's feet filled the fjord's mouth with land)
	if inside == null:
		g = t + (g - t) * smoothstep(MountainWorld.WATER_Y, MountainWorld.WATER_Y + 80.0, t)
		# (the places themselves as the map had them, flat: the airfields,
		# the capital, the factories; the near mountains' feet blended in
		# only past 40-65 % of their keep-out)
		g = t + (g - t) * _flat(w)
	return g


func _flat(w: Vector2) -> float:
	var k := 1.0
	for c: Vector3 in PM.KEEP_CIRCLES:
		k = minf(k, smoothstep(c.z * 0.4, c.z * 0.65, w.distance_to(Vector2(c.x, c.y))))
	return k


## The nearest mountain's (sample, peak) at a world point.
func _nearest(pm, w: Vector2) -> Array:
	var best := [Vector2(-1000.0, 1e9), null]
	for p in _cands(w):
		if not _box[p.id].has_point(w):
			continue
		var s: Vector2 = p.sample(w.x, w.y)
		if s.x > -999.0:
			return [s, p]
		if s.y < best[0].y:
			best = [s, p]
	return best


## The ground lifted under the chains: round each mountain a base growing
## with its height (~100 m under a 700 m one, ~600 m under the snow), the highest of the near ones, so the mountains
## close together rise from one massif (not stones on a plain), broken a
## little; nothing past the pad's reach; down to the map's own ground round
## the places kept clear (the passes and the airfields' valleys then gorges).
var _hmax := {}


func _lift(w: Vector2) -> float:
	var best := 0.0
	for p in _cands(w):
		if not _box[p.id].has_point(w):
			continue
		var s: Vector2 = p.sample(w.x, w.y)
		var d := 0.0 if s.x > -999.0 else s.y
		if d >= PM.PAD:
			continue
		# (little under the low green ones next to the plains: their lift's
		# edge stood as a long bank over the plain; most under the snow)
		# (a low plinth only: ~0.35 of the height read as a hill of earth
		# with the mountain standing on top; now the rock rises nearly
		# from the valley, ~100 m under a 1000 m one, ~170 m under the snow)
		var a := clampf(p.scale * float(_hmax[p.mesh]) * 0.13 - 30.0, 20.0, 200.0)
		best = maxf(best, a * (1.0 - smoothstep(250.0, PM.PAD, d)))
	if best <= 0.0:
		return 0.0
	var n := 0.78 + 0.22 * sin(w.x * 0.0017 + sin(w.y * 0.0009) * 2.0) * cos(w.y * 0.0013 - w.x * 0.0006)
	return best * n * _keep(w)


## The south mountains (grid x 29-101, y 62-101: the airfield's valley
## first, then all of Valdmark's mountains): their ground
## pressed down towards the river's level, the hills kept at a third of
## their relief (the map rose ~600 m from the river to the south and half
## a mountain's height was earth); the V is the mountains' to make, not
## the ground's. Fading back to the map's own over SECTOR_FADE outside it.
const SECTOR := Rect2(-13440.0, 7680.0, 46080.0, 24960.0)
const SECTOR_FADE := 4000.0
const HARBOUR_VILLAGE := Vector2(-9200.0, 4000.0)
const FLAT_BASE := 120.0 # metres the pressed ground centres on
const FLAT_KEEP := 0.3 # the share of the map's relief above it kept


## 1 inside the sector, down to 0 at SECTOR_FADE outside it.
func _sector(w: Vector2) -> float:
	var dx := maxf(maxf(SECTOR.position.x - w.x, 0.0), w.x - SECTOR.end.x)
	var dy := maxf(maxf(SECTOR.position.y - w.y, 0.0), w.y - SECTOR.end.y)
	# (not the Cold Harbour village: its street and rail bed are graded to
	# the map's own height)
	return (1.0 - smoothstep(0.0, SECTOR_FADE, Vector2(dx, dy).length())) * smoothstep(1400.0, 2600.0, w.distance_to(HARBOUR_VILLAGE))


## The map's height at a world point, pressed down in the sector.
func _flatten(w: Vector2, t: float) -> float:
	var k := _sector(w)
	if k <= 0.0 or t <= FLAT_BASE:
		return t
	return lerpf(t, FLAT_BASE + (t - FLAT_BASE) * FLAT_KEEP, k)


## 0 on the airfields (the runways, their ends and the aprons), 1 away:
## the woods round the mountains' feet keep off them (the mountains came
## close once the keep-outs shrank to the places themselves).
func _open(w: Vector2) -> float:
	var k := 1.0
	# our airfield: the runway east-west, the transport one north-south
	for r: Rect2 in [Rect2(4480.0, 21460.0, 6400.0, 600.0), Rect2(22740.0, 14080.0, 600.0, 6400.0)]:
		var dx := maxf(maxf(r.position.x - w.x, 0.0), w.x - r.end.x)
		var dy := maxf(maxf(r.position.y - w.y, 0.0), w.y - r.end.y)
		k = minf(k, smoothstep(0.0, 250.0, Vector2(dx, dy).length()))
	for c: Vector2 in [Vector2(7680.0, 21760.0), Vector2(23040.0, 16640.0)]:
		k = minf(k, smoothstep(700.0, 1000.0, w.distance_to(c)))
	return k


## Soft value noise 0..1 (cells of 700 and 260 m, smoothly blended), for
## the woods' clearings: blobs, not the stripes of a sine pattern.
func _blobs(w: Vector2) -> float:
	return 0.65 * _vnoise(w / 700.0, 11) + 0.35 * _vnoise(w / 260.0, 12)


func _vnoise(p: Vector2, seed: int) -> float:
	var i := Vector2i(floori(p.x), floori(p.y))
	var f := p - Vector2(i)
	f = f * f * (Vector2(3.0, 3.0) - 2.0 * f)
	var a := lerpf(_hash01(i.x, i.y, seed), _hash01(i.x + 1, i.y, seed), f.x)
	var b := lerpf(_hash01(i.x, i.y + 1, seed), _hash01(i.x + 1, i.y + 1, seed), f.x)
	return lerpf(a, b, f.y)


func _hash01(x: int, z: int, s: int) -> float:
	var n := (x * 73856093) ^ (z * 19349663) ^ (s * 83492791)
	n = (n ^ (n >> 13)) * 1274126177
	n = n ^ (n >> 16)
	return float(n & 0xffffff) / 16777216.0


## 1 where the ground may rise, down to 0 at the places kept clear;
## `skip`: that box left out (the runway's, for the valley: its own floor);
## `circle_r`: the places' circles this much at most (the valley's slopes
## come close to the airfield)
func _keep(w: Vector2, skip := [], circle_r := 1e9, boxes_only := false) -> float:
	var k := 1.0
	if not boxes_only:
		for c: Vector3 in PM.KEEP_CIRCLES:
			var r := minf(c.z, circle_r)
			k = minf(k, smoothstep(r, r + 1500.0, w.distance_to(Vector2(c.x, c.y))))
	for i in PM.KEEP_BOXES.size():
		if i in skip:
			continue
		var r: Rect2 = PM.KEEP_BOXES[i]
		var dx := maxf(maxf(r.position.x - w.x, 0.0), w.x - r.end.x)
		var dy := maxf(maxf(r.position.y - w.y, 0.0), w.y - r.end.y)
		k = minf(k, smoothstep(0.0, 700.0, Vector2(dx, dy).length()))
	return k


## The mountains near each 500 m cell of the pad being baked (in the
## mountains' order): a point looks at these only, not at all of them.
var _ix := {}
const TILE := 8000.0
const IX_CELL := 500.0


func _index(peaks: Array, box: Rect2) -> void:
	_ix.clear()
	for p in peaks:
		var b: Rect2 = _box[p.id].intersection(box.grow(IX_CELL))
		if not b.has_area():
			continue
		for cy in range(floori(b.position.y / IX_CELL), floori(b.end.y / IX_CELL) + 1):
			for cx in range(floori(b.position.x / IX_CELL), floori(b.end.x / IX_CELL) + 1):
				var k := Vector2i(cx, cy)
				if not _ix.has(k):
					_ix[k] = []
				_ix[k].append(p)


func _cands(w: Vector2) -> Array:
	return _ix.get(Vector2i(floori(w.x / IX_CELL), floori(w.y / IX_CELL)), [])


func _texels(bmin: Vector2, bmax: Vector2, o: float, t: float, n: int) -> Rect2i:
	var a := Vector2i(clampi(int(floor((bmin.x - o) / t)), 0, n - 1), clampi(int(floor((bmin.y - o) / t)), 0, n - 1))
	var b := Vector2i(clampi(int(ceil((bmax.x - o) / t)), 0, n - 1), clampi(int(ceil((bmax.y - o) / t)), 0, n - 1))
	return Rect2i(a, b - a + Vector2i.ONE)


func _pads(pm) -> void:
	var hi: Image = load("res://assets/terrain/valdmark_height.res")
	var fmt := hi.get_format()
	hi.convert(Image.FORMAT_RF)
	_hi = hi
	var hn := hi.get_width()
	var hs := 80000.0
	var by_foot := []
	for p in pm.peaks:
		# the foot: the median of the map's height under the outline's rim
		var rim := []
		for z in p.fh:
			for x in p.fw:
				var t: float = p.tops[z * p.fw + x] * p.scale
				if t >= 0.0 and t < 25.0:
					var rw: Vector2 = p.to_world2(p.f_origin + Vector2(x, z) * p.f_cell)
					rim.append(_map_h(rw) + _lift(rw))
		rim.sort()
		p.foot = rim[rim.size() / 2]
		p.base_y = p.foot - PM.SINK
		_meta["foot"][p.id] = p.foot
		print("%s (%s) foot (rim median) %.1f m, rim p10 %.1f p90 %.1f" % [p.id, p.mesh, p.foot, rim[rim.size() / 10], rim[rim.size() * 9 / 10]])
		var cl: Vector2 = p.to_world2(p.f_origin + Vector2(p.fw, p.fh) * p.f_cell * 0.5)
		by_foot.append([p.foot, [cl.x, cl.y, 4600.0, 6000.0]])
	# (the terrain shader keeps the farmland off four: the lowest, the only
	# ones with farmland round them; the south's plateau has none)
	by_foot.sort_custom(func(a, b): return a[0] < b[0])
	_meta["no_fields"] = by_foot.slice(0, 4).map(func(a): return a[1])
	# the patches: one for each 8 km tile of the map the mountains' reach
	# touches (one box over the whole chain was half the map, mostly plain)
	var tiles := {}
	for p in pm.peaks:
		var b: Rect2 = _box[p.id]
		for ty in range(floori(b.position.y / TILE), floori(b.end.y / TILE) + 1):
			for tx in range(floori(b.position.x / TILE), floori(b.end.x / TILE) + 1):
				var c := b.intersection(Rect2(tx * TILE, ty * TILE, TILE, TILE))
				if not c.has_area():
					continue
				var k := Vector2i(tx, ty)
				tiles[k] = (tiles[k] as Rect2).merge(c) if tiles.has(k) else c
	# (the sectors being reworked: their tiles whole, so their valleys can
	# be patched too, not only the ground round the mountains)
	for ty in range(floori(SECTOR.position.y / TILE), floori(SECTOR.end.y / TILE) + 1):
		for tx in range(floori(SECTOR.position.x / TILE), floori(SECTOR.end.x / TILE) + 1):
			var c := SECTOR.grow(SECTOR_FADE).intersection(Rect2(tx * TILE, ty * TILE, TILE, TILE))
			if c.has_area():
				var k := Vector2i(tx, ty)
				tiles[k] = (tiles[k] as Rect2).merge(c) if tiles.has(k) else c
	var di: Image = load("res://assets/terrain/valdmark_detail.res")
	var gi: Image = load("res://assets/terrain/valdmark_groves.res")
	# --only=x0,z0,x1,z1 (world metres): only the tiles touching it are baked
	# again, the others keep their files (named by tile, so they stay valid)
	var only := Rect2()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			var v := a.substr(7).split(",")
			only = Rect2(float(v[0]), float(v[1]), float(v[2]) - float(v[0]), float(v[3]) - float(v[1]))
	var old := {}
	for e in PM.read_meta().get("pads", []):
		if e.has("name"):
			old[e["name"]] = e
	var pads := []
	for k: Vector2i in tiles:
		var box: Rect2 = tiles[k]
		var name := "t%d_%d" % [k.x, k.y]
		if only.has_area() and not only.intersects(box) and old.has(name):
			pads.append(old[name])
			continue
		var near: Array = pm.peaks.filter(func(p): return _box[p.id].intersects(box))
		var sub = PM.new()
		sub.peaks.assign(near)
		var at := {"name": name}
		at["height"] = _pad_height(sub, box, hi, hs, hn, fmt, name)
		at["detail"] = _pad_detail(sub, box, di, name)
		at["groves"] = _pad_groves(sub, box, gi, name)
		pads.append(at)
		print("pad %s: %s .. %s, %d mountains" % [name, box.position, box.end, near.size()])
		sub.peaks.clear()
		sub.free()
	_meta["pads"] = pads
	_save_meta()
	# (the files of tiles no longer baked, and the old numbered ones, gone)
	var keep := {}
	for e in pads:
		keep[e["name"]] = true
	for fn in DirAccess.get_files_at(DIR):
		if fn.begins_with("pad_") and fn.ends_with(".res"):
			var nm := fn.trim_suffix(".res").split("_", true, 2)[2]
			if not keep.has(nm):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(DIR + fn))


# height (2560, 31.25 m)
func _pad_height(pm, box: Rect2, hi: Image, hs: float, hn: int, fmt: int, gidx: String) -> Array:
	var r := _texels(box.position, box.end, -hs * 0.5, hs / hn, hn)
	var ph := Image.create(r.size.x, r.size.y, false, Image.FORMAT_RF)
	for y in r.size.y:
		for x in r.size.x:
			var w := Vector2(-hs * 0.5 + (r.position.x + x + 0.5) * hs / hn, -hs * 0.5 + (r.position.y + y + 0.5) * hs / hn)
			ph.set_pixel(x, y, Color(_ground(pm, w, _flatten(w, hi.get_pixel(r.position.x + x, r.position.y + y).r)), 0, 0))
	ph.convert(fmt)
	ResourceSaver.save(ph, DIR + "pad_height_%s.res" % gidx)
	return [r.position.x, r.position.y]


# detail (8192, 7.8 m over the 64 km battle area): the residual faded
func _pad_detail(pm, box: Rect2, di: Image, gidx: String) -> Array:
	var dn := di.get_width()
	var ds := 64000.0
	var r := _texels(box.position, box.end, -ds * 0.5, ds / dn, dn)
	var pd := Image.create(r.size.x, r.size.y, false, di.get_format())
	for y in r.size.y:
		for x in r.size.x:
			var w := Vector2(-ds * 0.5 + (r.position.x + x + 0.5) * ds / dn, -ds * 0.5 + (r.position.y + y + 0.5) * ds / dn)
			var s: Vector2 = _nearest(pm, w)[0]
			var k := 1.0 if s.x > -999.0 else (1.0 - smoothstep(0.0, PM.PAD, s.y)) * (0.65 if s.y > 250.0 else 1.0)
			# (the places keep their own fine relief: Wolf Ravine's gully is
			# only that, the mountains near since the keep-outs shrank)
			if s.x <= -999.0:
				k *= _keep(w)
			var d := di.get_pixel(r.position.x + x, r.position.y + y).r * 255.0
			pd.set_pixel(x, y, Color((128.0 + (d - 128.0) * (1.0 - k)) / 255.0, 0, 0))
	ResourceSaver.save(pd, DIR + "pad_detail_%s.res" % gidx)
	return [r.position.x, r.position.y]


# groves (4096, 15.6 m)
func _pad_groves(pm, box: Rect2, gi: Image, gidx: String) -> Array:
	var gn := gi.get_width()
	var ds := 64000.0
	var r := _texels(box.position, box.end, -ds * 0.5, ds / gn, gn)
	var pg := Image.create(r.size.x, r.size.y, false, gi.get_format())
	for y in r.size.y:
		for x in r.size.x:
			var w := Vector2(-ds * 0.5 + (r.position.x + x + 0.5) * ds / gn, -ds * 0.5 + (r.position.y + y + 0.5) * ds / gn)
			var ns: Array = _nearest(pm, w)
			var s: Vector2 = ns[0]
			var o := gi.get_pixel(r.position.x + x, r.position.y + y).r
			var gv := o
			if s.x > -999.0:
				gv = 0.0
			elif s.y < PM.PAD:
				var zone := 1.0 - smoothstep(PM.PAD * 0.6, PM.PAD, s.y)
				var up: float = _ground(pm, w, _map_h(w)) - ns[1].foot
				# (thinning up the slopes and towards the rock; a strip of
				# meadow right at the foot)
				var thin := 1.0 - smoothstep(40.0, 240.0, up)
				var near := smoothstep(80.0, 320.0, s.y)
				# (the map's own woods, thinned: a made-up wavy pattern here
				# read as a chequerboard on the ground)
				var f := clampf(o * (0.15 + 0.85 * thin) * near, 0.0, 0.92)
				gv = lerpf(o, f, zone)
			# (the south mountains: fir woods as on the
			# references, with meadow clearings of the map's own woods and
			# soft blobs)
			# (and up the mountains' own lower slopes, the trees standing on
			# the model's surface: the woods climb into the rock, thinning out
			# at ~a quarter of its height, so the lifted ground and the
			# mountain read as one slope, not a mountain on a hill)
			var vb := _sector(w)
			if vb > 0.0:
				var wf := clampf(0.2 + 0.7 * o + 0.7 * _blobs(w), 0.0, 0.92)
				if s.x > -999.0:
					var hm: float = ns[1].scale * float(_hmax[ns[1].mesh])
					wf *= 1.0 - smoothstep(0.16, 0.28, s.x / hm)
				else:
					# (round the mountains' feet only: the valley's floor
					# keeps the map's own woods and meadows)
					wf *= 1.0 - smoothstep(600.0, 1500.0, s.y)
				gv = maxf(gv, wf * vb * _open(w))
			pg.set_pixel(x, y, Color(gv, 0, 0))
	ResourceSaver.save(pg, DIR + "pad_groves_%s.res" % gidx)
	return [r.position.x, r.position.y]
