extends SceneTree
## mountain_01 v3 (the supplied pack, assets/mountain_01): checks that both
## UVs and all four channels of the vertex colour survive the glTF import
## and every LOD, writes the three LOD meshes (LOD0 = the pack's own
## geometry, untouched; LOD1/LOD2 = Godot's meshoptimizer chain with every
## attribute kept, borders locked, unused vertices dropped), the collision
## grid (the surface's top, rasterised) and the ground's patches round it
## (levelled under the foot, an uneven ring of foothills, forest thinning
## upwards).
## godot --headless --path . --script res://tools/mountain_test/build_mountain_01.gd
const DIR := "res://assets/mountain_01/"
const GLB := "mountain_01_v3.glb"
const TARGETS := [30000, 10000]
const GRID := 440 # collision grid cells along x (z in proportion)
const NONE := -1000.0

func _init() -> void:
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	var err := doc.append_from_file(ProjectSettings.globalize_path(DIR + GLB), st)
	assert(err == OK)
	var meshes := [ArrayMesh.new(), ArrayMesh.new(), ArrayMesh.new()]
	var all_v := PackedVector3Array()
	var all_i := PackedInt32Array()
	for gn: GLTFNode in st.get_nodes():
		var im: ImporterMesh = (st.get_meshes()[gn.mesh] as GLTFMesh).mesh
		var name := String(gn.resource_name if gn.resource_name != "" else gn.get_name())
		assert(gn.xform == Transform3D.IDENTITY)
		var a: Array = im.get_surface_arrays(0)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var base := all_v.size()
		all_v.append_array(v)
		for i in idx:
			all_i.append(base + i)
		_add(meshes[0], name, a, idx)
		im.generate_lods(25.0, 60.0, [])
		var b: Array = im.get_surface_arrays(0)
		assert((b[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() == v.size())
		var sizes := []
		for li in im.get_surface_lod_count(0):
			sizes.append(im.get_surface_lod_indices(0, li).size() / 3)
		print(name, " lod chain ", sizes)
		for k in 2:
			var want: float = TARGETS[k] / 4.0
			var best := 0
			for li in sizes.size():
				if absf(sizes[li] - want) < absf(sizes[best] - want):
					best = li
			_add(meshes[k + 1], name, b, im.get_surface_lod_indices(0, best))
	for k in 3:
		ResourceSaver.save(meshes[k], DIR + "mountain_01_lod%d.res" % k)
	# the check, on the saved files: both UVs and the four colour channels
	for k in 3:
		var m: ArrayMesh = load(DIR + "mountain_01_lod%d.res" % k)
		var tris := 0
		for s in m.get_surface_count():
			var a := m.surface_get_arrays(s)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
			var uv2: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
			var col: PackedColorArray = a[Mesh.ARRAY_COLOR]
			tris += (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
			var mean := Vector4.ZERO
			var lo := Vector4.ONE
			var hi := Vector4.ZERO
			for c in col:
				var q := Vector4(c.r, c.g, c.b, c.a)
				mean += q
				lo = lo.min(q)
				hi = hi.max(q)
			mean /= maxf(col.size(), 1)
			print("LOD%d %s: verts %d uv %d uv2 %d colour %d  rgba mean %s min %s max %s" % [k, m.surface_get_name(s),
				v.size(), uv.size(), uv2.size(), col.size(), _v4(mean), _v4(lo), _v4(hi)])
			assert(uv.size() == v.size() and uv2.size() == v.size() and col.size() == v.size())
		print("LOD%d triangles %d" % [k, tris])
	M01.grass_texture().get_image().save_png(DIR + "grass_tile.png")
	var hg := _height_grid(all_v, all_i)
	_field(hg)
	_pads()
	quit()


func _v4(q: Vector4) -> String:
	return "(%.3f %.3f %.3f %.3f)" % [q.x, q.y, q.z, q.w]


## A surface of the given triangles, keeping only the vertices they use
## (every attribute carried over as it is).
func _add(mesh: ArrayMesh, name: String, a: Array, idx: PackedInt32Array) -> void:
	var nv := (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var remap := PackedInt32Array()
	remap.resize(nv)
	remap.fill(-1)
	var keep := PackedInt32Array()
	var ni := PackedInt32Array()
	ni.resize(idx.size())
	for i in idx.size():
		var o := idx[i]
		if remap[o] < 0:
			remap[o] = keep.size()
			keep.append(o)
		ni[i] = remap[o]
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	for t in Mesh.ARRAY_MAX:
		var src = a[t]
		if src == null or t == Mesh.ARRAY_INDEX:
			continue
		var dst = src.duplicate()
		dst.resize(keep.size())
		for i in keep.size():
			dst[i] = src[keep[i]]
		out[t] = dst
	out[Mesh.ARRAY_INDEX] = ni
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	mesh.surface_set_name(mesh.get_surface_count() - 1, name)


## The top of the surface over a grid (model units, NONE = no mountain),
## for the collision.
func _height_grid(v: PackedVector3Array, idx: PackedInt32Array) -> Array:
	var lo := Vector2(1e9, 1e9)
	var hi := Vector2(-1e9, -1e9)
	for p in v:
		lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.z))
		hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.z))
	var cell := (hi.x - lo.x) / float(GRID - 1)
	var nz := int(ceil((hi.y - lo.y) / cell)) + 1
	var g := PackedFloat32Array()
	g.resize(GRID * nz)
	g.fill(NONE)
	for t in range(0, idx.size(), 3):
		var a := v[idx[t]]
		var b := v[idx[t + 1]]
		var c := v[idx[t + 2]]
		var x0 := maxi(0, int(floor((minf(a.x, minf(b.x, c.x)) - lo.x) / cell)))
		var x1 := mini(GRID - 1, int(ceil((maxf(a.x, maxf(b.x, c.x)) - lo.x) / cell)))
		var z0 := maxi(0, int(floor((minf(a.z, minf(b.z, c.z)) - lo.y) / cell)))
		var z1 := mini(nz - 1, int(ceil((maxf(a.z, maxf(b.z, c.z)) - lo.y) / cell)))
		var top := maxf(a.y, maxf(b.y, c.y))
		var d := (b.x - a.x) * (c.z - a.z) - (c.x - a.x) * (b.z - a.z)
		for zi in range(z0, z1 + 1):
			for xi in range(x0, x1 + 1):
				var px := lo.x + xi * cell
				var pz := lo.y + zi * cell
				var y := top # (cells a triangle only grazes: its top)
				if absf(d) > 1e-12:
					var w1 := ((px - a.x) * (c.z - a.z) - (c.x - a.x) * (pz - a.z)) / d
					var w2 := ((b.x - a.x) * (pz - a.z) - (px - a.x) * (b.z - a.z)) / d
					var w0 := 1.0 - w1 - w2
					var e := 0.6 # (a cell's margin, in barycentric terms: rough, conservative)
					if w0 < -e or w1 < -e or w2 < -e:
						continue
					if w0 >= 0.0 and w1 >= 0.0 and w2 >= 0.0:
						y = a.y * w0 + b.y * w1 + c.y * w2
				var i := zi * GRID + xi
				g[i] = maxf(g[i], y)
	print("height grid %d x %d, cell %.5f, origin %s, top %.4f" % [GRID, nz, cell, lo, Array(g).max()])
	return [g, GRID, nz, cell, lo]


const M01 := preload("res://scripts/mountain_01.gd")

## The field (scripts/mountain_01.gd): the top in metres and the distance
## out from the outline (chamfer), over the grid widened by the pad's reach.
func _field(hg: Array) -> void:
	var g: PackedFloat32Array = hg[0]
	var gw: int = hg[1]
	var gh: int = hg[2]
	var cell: float = hg[3] * M01.SCALE
	var lo: Vector2 = hg[4] * M01.SCALE
	var m := int(ceil((M01.PAD + 150.0) / cell))
	var w := gw + 2 * m
	var h := gh + 2 * m
	var tops := PackedFloat32Array()
	var dist := PackedFloat32Array()
	tops.resize(w * h)
	dist.resize(w * h)
	for i in w * h:
		tops[i] = -1000.0
		dist[i] = 1e9
	for z in gh:
		for x in gw:
			var y := g[z * gw + x]
			if y > NONE + 1.0:
				var i := (z + m) * w + x + m
				tops[i] = y * M01.SCALE
				# (the outline: where the surface stands above the base; the
				# skirt under the ground is inside, but not the outline)
				if y >= 0.0:
					dist[i] = 0.0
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
		dist[i] = minf(dist[i], 1e5)
	ResourceSaver.save(Image.create_from_data(w, h, false, Image.FORMAT_RF, tops.to_byte_array()), DIR + "mountain_01_top.res")
	# (the distance only for the bake below, not shipped)
	_dist_img = Image.create_from_data(w, h, false, Image.FORMAT_RF, dist.to_byte_array())
	_meta = {"origin": [lo.x - m * cell, lo.y - m * cell], "cell": cell}
	_save_meta()
	print("field %d x %d, cell %.2f m" % [w, h, cell])


var _meta := {}
var _dist_img: Image

func _save_meta() -> void:
	var f := FileAccess.open(DIR + "mountain_01_site.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(_meta, "\t"))
	f.close()


## The ground's patches round the mountain: the map's height levelled to the
## foot under it, an uneven ring of foothills round it blended back into
## the map over PAD metres, the detail faded there, the groves cleared under
## the mountain and grown on the foothills, thinning upwards.
func _pads() -> void:
	var mt := M01.new()
	mt.load_field()
	mt.dists = _dist_img.get_data().to_float32_array()
	var hi: Image = load("res://assets/terrain/valdmark_height.res")
	var fmt := hi.get_format()
	hi.convert(Image.FORMAT_RF)
	_hi = hi
	var hn := hi.get_width()
	var hs := 80000.0
	# the foot: the median of the map's height under the outline's rim
	var rim := []
	for z in mt.fh:
		for x in mt.fw:
			var t := mt.tops[z * mt.fw + x]
			if t >= 0.0 and t < 25.0:
				var w := M01.to_world2(mt.f_origin + Vector2(x, z) * mt.f_cell)
				rim.append(_map_h(w))
	rim.sort()
	var P: float = rim[rim.size() / 2]
	_meta["foot"] = P
	print("foot (rim median) %.1f m, rim p10 %.1f p90 %.1f" % [P, rim[rim.size() / 10], rim[rim.size() * 9 / 10]])
	var bmin := Vector2(1e9, 1e9)
	var bmax := -bmin
	for c in [Vector2(0, 0), Vector2(mt.fw, 0), Vector2(0, mt.fh), Vector2(mt.fw, mt.fh)]:
		var w := M01.to_world2(mt.f_origin + c * mt.f_cell)
		bmin = bmin.min(w)
		bmax = bmax.max(w)
	# height (2560, 31.25 m)
	var r := _texels(bmin, bmax, -hs * 0.5, hs / hn, hn)
	var ph := Image.create(r.size.x, r.size.y, false, Image.FORMAT_RF)
	var hill_max := 0.0
	for y in r.size.y:
		for x in r.size.x:
			var w := Vector2(-hs * 0.5 + (r.position.x + x + 0.5) * hs / hn, -hs * 0.5 + (r.position.y + y + 0.5) * hs / hn)
			var t := hi.get_pixel(r.position.x + x, r.position.y + y).r
			var g := _ground(mt, w, t, P)
			hill_max = maxf(hill_max, _hill(mt, w))
			ph.set_pixel(x, y, Color(g, 0, 0))
	ph.convert(fmt)
	ResourceSaver.save(ph, DIR + "mountain_01_pad_height.res")
	_meta["pad_height"] = [r.position.x, r.position.y]
	print("foothills: highest %.0f m over the foot" % hill_max)
	# detail (8192, 7.8 m over the 64 km battle area): the residual faded
	var di: Image = load("res://assets/terrain/valdmark_detail.res")
	var dn := di.get_width()
	var ds := 64000.0
	r = _texels(bmin, bmax, -ds * 0.5, ds / dn, dn)
	var pd := Image.create(r.size.x, r.size.y, false, di.get_format())
	for y in r.size.y:
		for x in r.size.x:
			var w := Vector2(-ds * 0.5 + (r.position.x + x + 0.5) * ds / dn, -ds * 0.5 + (r.position.y + y + 0.5) * ds / dn)
			var s := mt.sample(w.x, w.y)
			var k := 1.0 if s.x > -999.0 else 1.0 - smoothstep(0.0, M01.PAD, s.y)
			var d := di.get_pixel(r.position.x + x, r.position.y + y).r * 255.0
			# (on the foothills a little of the map's own ripple back)
			k *= 0.65 if s.x <= -999.0 and s.y > 250.0 else 1.0
			pd.set_pixel(x, y, Color((128.0 + (d - 128.0) * (1.0 - k)) / 255.0, 0, 0))
	ResourceSaver.save(pd, DIR + "mountain_01_pad_detail.res")
	_meta["pad_detail"] = [r.position.x, r.position.y]
	# groves (4096, 15.6 m): none on the mountain; on the foothills a forest
	# dense at their feet, thinning upwards, in broken stands
	var gi: Image = load("res://assets/terrain/valdmark_groves.res")
	var gn := gi.get_width()
	r = _texels(bmin, bmax, -ds * 0.5, ds / gn, gn)
	var pg := Image.create(r.size.x, r.size.y, false, gi.get_format())
	for y in r.size.y:
		for x in r.size.x:
			var w := Vector2(-ds * 0.5 + (r.position.x + x + 0.5) * ds / gn, -ds * 0.5 + (r.position.y + y + 0.5) * ds / gn)
			var s := mt.sample(w.x, w.y)
			var o := gi.get_pixel(r.position.x + x, r.position.y + y).r
			var gv := o
			if s.x > -999.0:
				gv = 0.0
			elif s.y < M01.PAD:
				var zone := 1.0 - smoothstep(M01.PAD * 0.6, M01.PAD, s.y)
				var up := _ground(mt, w, _map_h(w), P) - P
				# (thinning up the slopes and towards the rock; a clear
				# strip of meadow right at the foot)
				var thin := 1.0 - smoothstep(40.0, 240.0, up)
				var near := smoothstep(80.0, 320.0, s.y)
				var n := 0.5 + 0.5 * sin(w.x * 0.009 + sin(w.y * 0.006) * 2.0) * cos(w.y * 0.008 - w.x * 0.0035)
				var f := clampf((n * 1.25 - 0.1) * (0.15 + 0.85 * thin) * near, 0.0, 0.92)
				gv = lerpf(o, f, zone)
			pg.set_pixel(x, y, Color(gv, 0, 0))
	ResourceSaver.save(pg, DIR + "mountain_01_pad_groves.res")
	_meta["pad_groves"] = [r.position.x, r.position.y]
	# the farmland keeps off the rock: none within this ring of the centre
	var cl := M01.to_world2(mt.f_origin + Vector2(mt.fw, mt.fh) * mt.f_cell * 0.5)
	_meta["no_fields"] = [cl.x, cl.y, 4600.0, 6000.0]
	_save_meta()


var _hi: Image

## The map's own height (coarse, nearest texel) at a world point.
func _map_h(w: Vector2) -> float:
	var hn := _hi.get_width()
	var u := clampi(int((w.x / 80000.0 + 0.5) * hn), 0, hn - 1)
	var v := clampi(int((w.y / 80000.0 + 0.5) * hn), 0, hn - 1)
	return _hi.get_pixel(u, v).r


## The foothills over the foot: an uneven ring of hills 100-350 m high
## round the mountain, their crest's height and distance varying round it,
## broken into separate hills.
func _hill(mt, w: Vector2) -> float:
	var s: Vector2 = mt.sample(w.x, w.y)
	if s.x > -999.0:
		return 0.0
	var l := M01.to_local2(w.x, w.y)
	var th := atan2(l.x, l.y)
	var amp := 110.0 + 210.0 * clampf(0.5 + 0.32 * sin(3.0 * th + 1.3) + 0.22 * sin(7.0 * th + 0.4) + 0.12 * sin(11.0 * th + 2.2), 0.0, 1.0)
	var crest := 950.0 + 380.0 * sin(2.0 * th + 2.1) + 160.0 * sin(5.0 * th + 0.7)
	var ring := exp(-pow((s.y - crest) / 620.0, 2.0)) * smoothstep(0.0, 380.0, s.y)
	var broken := 0.8 + 0.3 * sin(w.x * 0.0023 + 1.7 + sin(w.y * 0.0011) * 1.6) * cos(w.y * 0.0019 - w.x * 0.0007 + 0.4)
	return amp * ring * broken


## The ground's new height at a world point: levelled under the mountain,
## the foothills round it, blended back into the map over PAD metres.
func _ground(mt, w: Vector2, t: float, P: float) -> float:
	var s: Vector2 = mt.sample(w.x, w.y)
	if s.x > -999.0:
		if s.x < 60.0:
			return P
		return minf(maxf(t, P - 40.0), P + s.x - 60.0)
	var k := 1.0 - smoothstep(0.0, M01.PAD, s.y)
	return lerpf(t, P, k) + _hill(mt, w)


## The texel rectangle of a map (origin, texel size, texels a side) over a
## world box.
func _texels(bmin: Vector2, bmax: Vector2, o: float, t: float, n: int) -> Rect2i:
	var a := Vector2i(clampi(int(floor((bmin.x - o) / t)), 0, n - 1), clampi(int(floor((bmin.y - o) / t)), 0, n - 1))
	var b := Vector2i(clampi(int(ceil((bmax.x - o) / t)), 0, n - 1), clampi(int(ceil((bmax.y - o) / t)), 0, n - 1))
	return Rect2i(a, b - a + Vector2i.ONE)
