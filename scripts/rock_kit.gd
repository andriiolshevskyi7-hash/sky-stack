class_name RockKit
extends RefCounted
## The artist's rock kit (docs/concepts/mountains/rock_kit_01.png) as 3D
## models, built in code from the sheet as the planes are, and baked by
## tools/build_rocks.gd into assets/rocks/rock_<kind>_l<lod>.res:
##   wall    - a big cliff-wall module (~80 m high, ~100 m wide, ~28 m deep)
##   corner  - a cliff corner (two wings meeting at a front arris, ~75 m)
##   tooth   - a rock tooth (~30 m)
##   boulder - a chipped block (~13 m)
##   slab    - a sloping chipped block (~30 m long, rising to ~13 m)
##   debris  - a pile of broken rock (~18 m across)
## Every column is its own faceted prism (its own thickness and height, a
## pointed top), set back in tiers: the shelves between the tiers real steps
## of the geometry; deep gaps between the columns, a dark core behind them.
## Flat faces (the shader lights each face in its palette step, the cliff
## texture on the face's own plane); UV.x: the height of the face's top edge
## (the snow's ragged lip hangs from it), UV.y: 1 on the dark core.
## LOD 0 near (6-7 sided columns, tiers, pointed tops, the small rocks at
## the foot), 1 middle (5 sides, flat tops, no small rocks), 2 far (a few
## broad 4-sided blocks of the same outline).

const KINDS := ["wall", "corner", "tooth", "boulder", "slab", "debris"]
const LODS := 3
## the models' rough size (metres: half the footprint, height), for the
## placement
const SIZE := {
	"wall": Vector2(50.0, 80.0), "corner": Vector2(36.0, 75.0), "tooth": Vector2(6.0, 30.0),
	"boulder": Vector2(8.0, 13.0), "slab": Vector2(16.0, 13.0), "debris": Vector2(9.0, 5.0),
}


## The snow lip's step for a model (its local metres): ~2% of its height.
static func lip(kind: String) -> float:
	return maxf(0.25, SIZE[kind].y * 0.02)


static func path(kind: String, lod: int) -> String:
	return "res://assets/rocks/rock_%s_l%d.res" % [kind, lod]


static func load_mesh(kind: String, lod: int) -> Mesh:
	var p := path(kind, lod)
	if ResourceLoader.exists(p):
		return load(p)
	return build(kind, lod)


# --- the builder ------------------------------------------------------------

var v := PackedVector3Array()
var uv := PackedVector2Array()
var lod := 0


func _tri(a: Vector3, b: Vector3, c: Vector3, ta: float, tb: float, tc: float, core: float) -> void:
	v.append_array([a, b, c])
	uv.append_array([Vector2(ta, core), Vector2(tb, core), Vector2(tc, core)])


## A column: centre c (x, z), radius r, its tiers `segs` ([top y, inset
## scale], bottom to top), from y0 (buried) up. opt: sides, sz (depth
## stretch), rot, tip (pointed top's height), tilt (the top's slope x, z),
## seed, core, taper (the top tier's top scale: pointed columns), y0.
func column(c: Vector2, r: float, segs: Array, opt := {}) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(opt.get("seed", 1))
	var n: int = opt.get("sides", 6)
	if lod == 1:
		n = mini(n, 5)
	elif lod == 2:
		n = 4
	var sz: float = opt.get("sz", 1.0)
	var rot: float = opt.get("rot", rng.randf() * TAU)
	var core := 1.0 if opt.get("core", false) else 0.0
	var tilt: Vector2 = opt.get("tilt", Vector2.ZERO)
	var pts: Array[Vector2] = []
	for k in n:
		var a := rot + TAU * (float(k) + rng.randf_range(-0.22, 0.22)) / n
		var rr := r * rng.randf_range(0.82, 1.12)
		var p := Vector2(cos(a), sin(a) * sz) * rr
		pts.append(p.rotated(rot * 0.3))
	if lod == 2 and segs.size() > 1:
		segs = [segs[segs.size() - 1]]
	var yb: float = opt.get("y0", -3.0)
	for si in segs.size():
		var yt: float = segs[si][0]
		var s: float = segs[si][1]
		var last := si == segs.size() - 1
		var st := s * (float(opt.get("taper", 0.8)) if last else 0.93)
		var bot: Array[Vector3] = []
		var top: Array[Vector3] = []
		for p in pts:
			bot.append(Vector3(c.x + p.x * s, yb, c.y + p.y * s))
			var ty := yt + (tilt.dot(p * st) if last else 0.0)
			top.append(Vector3(c.x + p.x * st, ty, c.y + p.y * st))
		for k in n:
			var k2 := (k + 1) % n
			_tri(bot[k], bot[k2], top[k2], top[k].y, top[k2].y, top[k2].y, core)
			_tri(bot[k], top[k2], top[k], top[k].y, top[k2].y, top[k].y, core)
		if not last:
			# the shelf: a flat step in to the next tier
			var sn: float = segs[si + 1][1]
			for k in n:
				var k2 := (k + 1) % n
				var i0 := top[k]
				var i1 := top[k2]
				var o0 := Vector3(c.x + pts[k].x * sn, yt, c.y + pts[k].y * sn)
				var o1 := Vector3(c.x + pts[k2].x * sn, yt, c.y + pts[k2].y * sn)
				_tri(i0, i1, o1, yt, yt, yt, core)
				_tri(i0, o1, o0, yt, yt, yt, core)
		else:
			var tip: float = opt.get("tip", 0.0) if lod == 0 else 0.0
			var cy := 0.0
			for t in top:
				cy += t.y
			cy /= n
			var off := Vector2(rng.randf_range(-0.25, 0.25), rng.randf_range(-0.25, 0.25)) * r * st
			var apex := Vector3(c.x + off.x, cy + tip, c.y + off.y)
			for k in n:
				var k2 := (k + 1) % n
				_tri(top[k], top[k2], apex, apex.y, apex.y, apex.y, core)
		yb = yt


func commit() -> ArrayMesh:
	var nrm := PackedVector3Array()
	nrm.resize(v.size())
	for i in range(0, v.size(), 3):
		var nn := (v[i + 1] - v[i]).cross(v[i + 2] - v[i]).normalized()
		nrm[i] = nn
		nrm[i + 1] = nn
		nrm[i + 2] = nn
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nrm
	arr[Mesh.ARRAY_TEX_UV] = uv
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


## The tiers of a column `h` high: steps in at the shared shelf levels
## (fractions of the module's height H) that lie under its top.
static func tiers(rng: RandomNumberGenerator, h: float, H: float, levels: Array, insets := [1.0, 0.8, 0.66, 0.55]) -> Array:
	var segs := []
	var i := 0
	for L: float in levels:
		var y := L * H + rng.randf_range(-0.04, 0.04) * H
		if y < h - 0.12 * H:
			segs.append([y, insets[i]])
			i += 1
	segs.append([h, insets[i]])
	return segs


static func build(kind: String, p_lod: int) -> ArrayMesh:
	var b := RockKit.new()
	b.lod = p_lod
	b.call("_" + kind)
	return b.commit()


# --- the kit: each model as on the sheet -------------------------------------

## A tiered row of columns along a line (from a to b, its normal facing
## the front +n): widths w0..w1, heights by `hk` (fractions of H), each
## pointed, tapering; the shorter front rows' snowy tops are the sheet's
## shelves in front of the taller rows behind.
func row(a: Vector2, b: Vector2, H: float, hk: Vector2, w: Vector2, rng: RandomNumberGenerator, seed0: int, hfun := Callable()) -> void:
	var L := a.distance_to(b)
	var d := (b - a) / maxf(L, 0.001)
	var t := 0.0
	var i := 0
	while t < L - 1.5:
		var ww := minf(rng.randf_range(w.x, w.y), L - t)
		var tc := t + ww * 0.5
		var h := H * rng.randf_range(hk.x, hk.y)
		if hfun.is_valid():
			h *= float(hfun.call(tc / L))
		var r := ww * rng.randf_range(0.5, 0.6)
		var segs := [[h, 1.0]]
		if h > 0.6 * H and lod < 2 and rng.randf() < 0.6:
			segs = [[h * rng.randf_range(0.5, 0.65), 1.0], [h, 0.82]]
		column(a + d * tc + Vector2(-d.y, d.x) * rng.randf_range(-1.2, 1.2), r, segs,
			{"sides": 6 + (i % 2), "sz": rng.randf_range(1.0, 1.35), "rot": d.angle() + rng.randf_range(-0.35, 0.35),
			"tip": r * rng.randf_range(0.15, 0.5), "taper": rng.randf_range(0.78, 0.92), "seed": seed0 + i})
		t += ww * rng.randf_range(0.7, 0.9)
		i += 1


## Small pointed rocks at the foot.
func talus(n: int, rng: RandomNumberGenerator, at: Callable, seed0: int) -> void:
	if lod > 0:
		return
	for i in n:
		var r := rng.randf_range(1.4, 3.6)
		column(at.call(rng), r, [[r * rng.randf_range(1.5, 3.5), 1.0]],
			{"sides": 6, "tip": r * rng.randf_range(0.4, 0.9), "taper": rng.randf_range(0.55, 0.75), "seed": seed0 + i,
			"tilt": Vector2(rng.randf_range(-0.3, 0.3), rng.randf_range(-0.3, 0.3))})


## Row 1: the big cliff wall - a broad trapezoid of columns: four rows
## stepping back and up (the front rows ending at the sheet's snow bands
## at ~0.4 and ~0.7 of the height, the back row the top), each row a
## little narrower than the one in front; small rocks at the foot, a dark
## core behind.
func _wall() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 101
	var H := 80.0
	var wk := 2.5 if lod == 2 else 1.0
	var rows := [[12.0, 50.0, Vector2(0.4, 0.62)], [5.0, 46.0, Vector2(0.55, 0.8)], [-2.0, 41.0, Vector2(0.6, 0.85)], [-9.0, 35.0, Vector2(0.86, 1.0)]]
	var ends := func(u: float) -> float: return 1.0 - 0.25 * smoothstep(0.75, 1.0, absf(u * 2.0 - 1.0))
	for ri in rows.size():
		if (lod == 2 and (ri == 1 or ri == 2)) or (lod == 1 and ri == 2):
			continue
		var r: Array = rows[ri]
		row(Vector2(-r[1], r[0]), Vector2(r[1], r[0]), H, r[2], Vector2(6.0, 11.0) * wk, rng, 100 * ri, ends)
	talus(12, rng, func(g: RandomNumberGenerator) -> Vector2: return Vector2(g.randf_range(-48.0, 48.0), g.randf_range(15.0, 19.0)), 900)
	_core_box(Vector3(-36.0, -3.0, -11.0), Vector3(36.0, H * 0.45, 8.0))


## The dark core behind the columns (seen through the gaps between them).
func _core_box(a: Vector3, b: Vector3) -> void:
	var c := [Vector3(a.x, a.y, a.z), Vector3(b.x, a.y, a.z), Vector3(b.x, a.y, b.z), Vector3(a.x, a.y, b.z)]
	for k in 4:
		var p0: Vector3 = c[k]
		var p1: Vector3 = c[(k + 1) % 4]
		var q0 := Vector3(p0.x, b.y, p0.z)
		var q1 := Vector3(p1.x, b.y, p1.z)
		_tri(p0, p1, q1, b.y, b.y, b.y, 1.0)
		_tri(p0, q1, q0, b.y, b.y, b.y, 1.0)


## Row 2: the corner - two wings going back from a front arris that runs
## the full height; on each wing the rows step back and up as the wall's.
func _corner() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 202
	var H := 75.0
	var wk := 2.5 if lod == 2 else 1.0
	var dirs := [Vector2(-1.0, -1.0).normalized(), Vector2(1.0, -1.0).normalized()]
	var rows := [[0.0, Vector2(0.35, 0.6)], [7.0, Vector2(0.55, 0.8)], [14.0, Vector2(0.85, 1.0)]]
	for wi in 2:
		var d: Vector2 = dirs[wi]
		var inw: Vector2 = dirs[1 - wi]
		for ri in rows.size():
			if lod == 2 and ri == 1:
				continue
			var off: float = rows[ri][0]
			var a: Vector2 = inw * off + d * (off + (0.0 if wi == 0 else 3.0))
			row(a, a + d * (42.0 - off), H, rows[ri][1], Vector2(5.5, 10.0) * wk, rng, 1000 + 100 * (wi * 3 + ri),
				func(u: float) -> float: return 1.0 - 0.15 * u)
	# the arris: the corner's full-height columns
	for i in (1 if lod == 2 else 3):
		var r := rng.randf_range(4.0, 5.5) * (1.6 if lod == 2 else 1.0)
		column(Vector2(rng.randf_range(-2.0, 2.0), -2.0 - 4.0 * i), r, [[H * rng.randf_range(0.5, 0.6), 1.0], [H * rng.randf_range(0.96, 1.04), 0.85]],
			{"sides": 7, "tip": r * 1.0, "taper": 0.7, "seed": 1900 + i})
	talus(9, rng, func(g: RandomNumberGenerator) -> Vector2:
		var a := g.randf_range(-2.4, -0.7)
		return Vector2(cos(a), -sin(a)) * g.randf_range(5.0, 30.0) + Vector2(0.0, 6.0), 1950)
	for wi in 2:
		var d: Vector2 = dirs[wi]
		var inw: Vector2 = dirs[1 - wi]
		column(d * 22.0 + inw * 12.0, 8.0, [[H * 0.45, 1.0]], {"core": true, "sides": 4, "sz": 2.5, "rot": d.angle(), "seed": 9 + wi, "taper": 1.0})


## Row 3: the tooth - a cone of spires: the tallest pointed in the middle,
## rings of lower ones round it.
func _tooth() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 303
	var H := 30.0
	column(Vector2.ZERO, 4.0, [[H * 0.55, 1.0], [H - 3.0, 0.8]], {"sides": 7, "sz": 1.1, "tip": 3.5, "taper": 0.4, "seed": 1})
	var rings := [[5, 4.2, Vector2(2.4, 3.2), Vector2(0.45, 0.72)], [7, 7.5, Vector2(1.8, 2.6), Vector2(0.2, 0.4)]]
	for ri in rings.size():
		var g: Array = rings[ri]
		var n: int = g[0]
		if lod == 2:
			n = 3 if ri == 0 else 0
		var a0 := rng.randf() * TAU
		for i in n:
			var a: float = a0 + TAU * (float(i) + rng.randf_range(-0.25, 0.25)) / g[0]
			var p := Vector2(cos(a), sin(a)) * float(g[1]) * rng.randf_range(0.85, 1.15)
			var r := rng.randf_range(g[2].x, g[2].y)
			var h := H * rng.randf_range(g[3].x, g[3].y)
			column(p, r, [[h, 1.0]], {"sides": 6, "sz": 1.15, "tip": r * rng.randf_range(0.6, 1.2), "taper": rng.randf_range(0.4, 0.6), "seed": 10 + ri * 10 + i})
	talus(6, rng, func(q: RandomNumberGenerator) -> Vector2:
		var a := q.randf() * TAU
		return Vector2(cos(a), sin(a)) * q.randf_range(8.5, 11.0), 40)


## Chunky pieces of broken rock with tilted, cut tops: the boulder, the
## sloping slab and the pile are each a cluster of them.
func _chunks(pieces: Array, seed0: int) -> void:
	pieces.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1])
	var keep := pieces.size()
	if lod == 1:
		keep = 0
		for p: Array in pieces:
			if p[1] >= 1.2:
				keep += 1
	elif lod == 2:
		keep = mini(3, pieces.size())
	for i in keep:
		var p: Array = pieces[i]
		column(p[0], p[1], p[2], {"sides": p[4], "sz": p[5], "tilt": p[3], "seed": seed0 + i, "y0": -1.5, "taper": p[6] if p.size() > 6 else 0.78})


## Row 4: the chipped block - one big block of a few broad, cut faces.
func _boulder() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 404
	var pieces := []
	pieces.append([Vector2(0.0, 0.0), 6.5, [[7.5, 1.0], [11.5, 0.82]], Vector2(0.22, -0.18), 6, 1.1, 0.75])
	pieces.append([Vector2(-4.5, 2.0), 4.6, [[8.5, 1.0]], Vector2(-0.3, 0.15), 5, 1.2, 0.8])
	pieces.append([Vector2(4.2, 2.2), 4.0, [[6.0, 1.0]], Vector2(0.35, 0.1), 5, 1.1, 0.8])
	for i in 7:
		var a := rng.randf() * TAU
		pieces.append([Vector2(cos(a), sin(a)) * rng.randf_range(6.5, 9.0), rng.randf_range(0.6, 1.6), [[rng.randf_range(0.8, 2.5), 1.0]],
			Vector2(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.5, 0.5)), 5, 1.0])
	_chunks(pieces, 40)


## Row 5: the sloping chipped block - slabs along x, their tops rising.
func _slab() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 505
	var pieces := []
	var x := -15.0
	while x < 14.0:
		var w := rng.randf_range(4.5, 6.5)
		var cx := x + w * 0.5
		var h := 3.0 + (cx + 15.0) / 30.0 * 10.0 + rng.randf_range(-1.0, 1.0)
		pieces.append([Vector2(cx, rng.randf_range(-1.5, 1.5)), w * 0.62, [[h, 1.0]], Vector2(0.7, rng.randf_range(-0.15, 0.15)), 5, 1.5, 0.88])
		x += w * 0.85
	for i in 7:
		pieces.append([Vector2(rng.randf_range(-17.0, 17.0), rng.randf_range(6.0, 9.0) * (1.0 if i % 2 == 0 else -1.0)), rng.randf_range(0.6, 1.8),
			[[rng.randf_range(0.8, 2.5), 1.0]], Vector2(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.5, 0.5)), 5, 1.0])
	_chunks(pieces, 50)


## Row 6: the pile of broken rock.
func _debris() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 606
	var pieces := []
	pieces.append([Vector2(0.0, 0.0), 3.2, [[5.5, 1.0]], Vector2(0.3, -0.2), 5, 1.1])
	pieces.append([Vector2(-3.5, 1.0), 2.6, [[4.0, 1.0]], Vector2(-0.4, 0.2), 5, 1.0])
	for i in 16:
		var d := sqrt(rng.randf()) * 8.5
		var a := rng.randf() * TAU
		pieces.append([Vector2(cos(a), sin(a)) * d, rng.randf_range(0.7, 2.6) * (1.0 - 0.4 * d / 8.5), [[1.0 + (1.0 - d / 8.5) * 3.5 * rng.randf_range(0.6, 1.2), 1.0]],
			Vector2(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.5, 0.5)), 5, rng.randf_range(0.9, 1.3)])
	_chunks(pieces, 60)
