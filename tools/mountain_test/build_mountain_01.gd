extends SceneTree
## mountain_01 (the supplied pack, assets/mountain_01): checks that UV2 and
## the vertex colour survive the glTF import, writes the three LOD meshes
## (LOD0 = the pack's own geometry, untouched; LOD1/LOD2 = Godot's
## meshoptimizer chain with every attribute kept) and the height grid the
## game uses for the mountain's collision (the surface's top, rasterised).
## godot --headless --path . --script res://tools/mountain_test/build_mountain_01.gd
const DIR := "res://assets/mountain_01/"
const PARTS := ["back_left", "back_right", "front_left", "front_right"]
const TARGETS := [30000, 10000]
const GRID := 320 # height grid cells along x (z in proportion)

func _init() -> void:
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	var err := doc.append_from_file(ProjectSettings.globalize_path(DIR + "mountain_01.glb"), st)
	assert(err == OK)
	var lod0 := ArrayMesh.new()
	var lods := [ArrayMesh.new(), ArrayMesh.new()]
	var counts := [0, 0, 0]
	var all_v := PackedVector3Array()
	var all_i := PackedInt32Array()
	var nodes := st.get_nodes()
	for gn: GLTFNode in nodes:
		var gm: GLTFMesh = st.get_meshes()[gn.mesh]
		var im: ImporterMesh = gm.mesh
		var name := String(gn.resource_name if gn.resource_name != "" else gn.get_name())
		assert(gn.xform == Transform3D.IDENTITY)
		var a: Array = im.get_surface_arrays(0)
		var uv2: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
		var col: PackedColorArray = a[Mesh.ARRAY_COLOR]
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var cr := 0.0
		for c in col:
			cr += c.r
		print("%s: verts %d tris %d uv2 %d colour %d (mean r %.4f) first r %s" % [name, v.size(), idx.size() / 3,
			uv2.size(), col.size(), cr / maxf(col.size(), 1), [col[0].r, col[7].r]])
		assert(uv2.size() == v.size() and col.size() == v.size())
		var base := all_v.size()
		all_v.append_array(v)
		for i in idx:
			all_i.append(base + i)
		lod0.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		lod0.surface_set_name(lod0.get_surface_count() - 1, name)
		counts[0] += idx.size() / 3
		# the LOD chain (meshoptimizer, attribute- and seam-aware)
		im.generate_lods(25.0, 60.0, [])
		var b: Array = im.get_surface_arrays(0)
		var n := im.get_surface_lod_count(0)
		var sizes := []
		for li in n:
			sizes.append(im.get_surface_lod_indices(0, li).size() / 3)
		print("  lod chain: ", sizes, " verts after ", (b[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
		for k in 2:
			var want: float = TARGETS[k] / 4.0
			var best := -1
			for li in n:
				if best < 0 or absf(sizes[li] - want) < absf(sizes[best] - want):
					best = li
			var c := b.duplicate()
			c[Mesh.ARRAY_INDEX] = im.get_surface_lod_indices(0, best)
			lods[k].add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, c)
			lods[k].surface_set_name(lods[k].get_surface_count() - 1, name)
			counts[k + 1] += sizes[best]
	print("LOD triangles: ", counts)
	ResourceSaver.save(lod0, DIR + "mountain_01_lod0.res")
	ResourceSaver.save(lods[0], DIR + "mountain_01_lod1.res")
	ResourceSaver.save(lods[1], DIR + "mountain_01_lod2.res")
	var hg := _height_grid(all_v, all_i)
	_field(hg)
	_pads()
	quit()


## The top of the surface over a grid (model units, NaN-free: -1 = no
## mountain), for the collision.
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
	g.fill(-1.0)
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
	var img := Image.create_from_data(GRID, nz, false, Image.FORMAT_RF, g.to_byte_array())
	ResourceSaver.save(img, DIR + "mountain_01_height.res")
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
			if y >= 0.0:
				var i := (z + m) * w + x + m
				tops[i] = y * M01.SCALE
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
	var data := PackedFloat32Array()
	data.resize(w * h * 2)
	for i in w * h:
		data[i * 2] = tops[i]
		data[i * 2 + 1] = minf(dist[i], 1e5)
	var img := Image.create_from_data(w, h, false, Image.FORMAT_RGF, data.to_byte_array())
	ResourceSaver.save(img, DIR + "mountain_01_field.res")
	_meta = {"origin": [lo.x - m * cell, lo.y - m * cell], "cell": cell}
	_save_meta()
	print("field %d x %d, cell %.2f m" % [w, h, cell])


var _meta := {}

func _save_meta() -> void:
	var f := FileAccess.open(DIR + "mountain_01_site.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(_meta, "\t"))
	f.close()


## The ground's patches round the mountain: the map's height levelled to the
## foot and blended out, the detail faded, the groves cleared under it and
## a ring of firs round the foot.
func _pads() -> void:
	var mt := M01.new()
	mt.load_field()
	var hi: Image = load("res://assets/terrain/valdmark_height.res")
	var fmt := hi.get_format()
	hi.convert(Image.FORMAT_RF)
	var hn := hi.get_width()
	var hs := 80000.0
	# the foot: the median of the map's height under the outline's rim
	var rim := []
	for z in mt.fh:
		for x in mt.fw:
			var t := mt.tops[z * mt.fw + x]
			if t >= 0.0 and t < 25.0:
				var w := M01.to_world2(mt.f_origin + Vector2(x, z) * mt.f_cell)
				var u := clampi(int((w.x / hs + 0.5) * hn), 0, hn - 1)
				var v := clampi(int((w.y / hs + 0.5) * hn), 0, hn - 1)
				rim.append(hi.get_pixel(u, v).r)
	rim.sort()
	var P: float = rim[rim.size() / 2]
	_meta["foot"] = P
	print("foot (rim median) %.1f m, rim p10 %.1f p90 %.1f" % [P, rim[rim.size() / 10], rim[rim.size() * 9 / 10]])
	# the field's world box
	var bmin := Vector2(1e9, 1e9)
	var bmax := -bmin
	for c in [Vector2(0, 0), Vector2(mt.fw, 0), Vector2(0, mt.fh), Vector2(mt.fw, mt.fh)]:
		var w := M01.to_world2(mt.f_origin + c * mt.f_cell)
		bmin = bmin.min(w)
		bmax = bmax.max(w)
	# height (2560, 31.25 m)
	var r := _texels(bmin, bmax, -hs * 0.5, hs / hn, hn)
	var ph := Image.create(r.size.x, r.size.y, false, Image.FORMAT_RF)
	for y in r.size.y:
		for x in r.size.x:
			var w := Vector2(-hs * 0.5 + (r.position.x + x + 0.5) * hs / hn, -hs * 0.5 + (r.position.y + y + 0.5) * hs / hn)
			var t := hi.get_pixel(r.position.x + x, r.position.y + y).r
			ph.set_pixel(x, y, Color(_ground(mt, w, t, P), 0, 0))
	ph.convert(fmt)
	ResourceSaver.save(ph, DIR + "mountain_01_pad_height.res")
	_meta["pad_height"] = [r.position.x, r.position.y]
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
			pd.set_pixel(x, y, Color((128.0 + (d - 128.0) * (1.0 - k)) / 255.0, 0, 0))
	ResourceSaver.save(pd, DIR + "mountain_01_pad_detail.res")
	_meta["pad_detail"] = [r.position.x, r.position.y]
	# groves (4096, 15.6 m): none under the mountain, a ring of firs round it
	var gi: Image = load("res://assets/terrain/valdmark_groves.res")
	var gn := gi.get_width()
	r = _texels(bmin, bmax, -ds * 0.5, ds / gn, gn)
	var pg := Image.create(r.size.x, r.size.y, false, gi.get_format())
	for y in r.size.y:
		for x in r.size.x:
			var w := Vector2(-ds * 0.5 + (r.position.x + x + 0.5) * ds / gn, -ds * 0.5 + (r.position.y + y + 0.5) * ds / gn)
			var s := mt.sample(w.x, w.y)
			var o := gi.get_pixel(r.position.x + x, r.position.y + y).r
			var d_out := s.y
			if s.x > -999.0:
				# (on the sunk foot, under the ground: firs too; higher: none)
				o = 0.0
				d_out = 0.0 if s.x < M01.SINK - 5.0 else 1e9
			var ring := 1.0 - smoothstep(M01.FIRS * 0.45, M01.FIRS, d_out)
			var n := 0.5 + 0.5 * sin(w.x * 0.011 + sin(w.y * 0.007) * 2.0) * cos(w.y * 0.009 - w.x * 0.003)
			var gv := maxf(o, clampf(ring * (0.45 + 0.65 * n), 0.0, 0.95))
			pg.set_pixel(x, y, Color(gv, 0, 0))
	ResourceSaver.save(pg, DIR + "mountain_01_pad_groves.res")
	_meta["pad_groves"] = [r.position.x, r.position.y]
	_save_meta()


## The ground's new height at a world point: levelled under the mountain,
## blended back over PAD metres out from the outline.
func _ground(mt, w: Vector2, t: float, P: float) -> float:
	var s: Vector2 = mt.sample(w.x, w.y)
	if s.x > -999.0:
		if s.x < 60.0:
			return P
		return minf(maxf(t, P - 40.0), P + s.x - 60.0)
	var k := 1.0 - smoothstep(0.0, M01.PAD, s.y)
	return lerpf(t, P, k)


## The texel rectangle of a map (origin, texel size, texels a side) over a
## world box.
func _texels(bmin: Vector2, bmax: Vector2, o: float, t: float, n: int) -> Rect2i:
	var a := Vector2i(clampi(int(floor((bmin.x - o) / t)), 0, n - 1), clampi(int(floor((bmin.y - o) / t)), 0, n - 1))
	var b := Vector2i(clampi(int(ceil((bmax.x - o) / t)), 0, n - 1), clampi(int(ceil((bmax.y - o) / t)), 0, n - 1))
	return Rect2i(a, b - a + Vector2i.ONE)
