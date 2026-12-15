class_name Bridges
extends Node3D
## The three bridges over the Siver and the pontoon crossing (MAP_SPEC 4,
## 5), from the bridges' model sheet (BridgeKit). Each finds its crossing on
## the map itself (the river's deepest water near the MAP_SPEC point, the
## shortest way across from there), is as long as the water wants in whole
## units, and stands on approach embankments where its deck lies over the
## banks; a barrier and a guard booth at both ends, two AA positions on the
## south (our) approach. A whole and a ruined model of each (missions 5-6:
## `set_ruined`). The lamps lit at dusk and night.

const SITES := [
	{"name": "west", "grid": Vector2(50, 51), "type": "stone"},
	{"name": "middle", "grid": Vector2(65, 52), "type": "conc"},
	{"name": "east", "grid": Vector2(80, 50), "type": "truss"},
	{"name": "pontoon", "grid": Vector2(58, 49), "type": "pont"},
]
## the LODs' far ends (BridgeKit.mesh lod 0..2)
const LOD_END := [600.0, 2600.0, 14000.0]
## the embankments' slope (rise over run) and their sides'
const RAMP := 0.09
const RAMP_SIDE := 1.3
const ROAD := Color(0.62, 0.6, 0.68, BridgeKit.PLAIN)
const EARTH := Color(0.5, 0.48, 0.58, BridgeKit.PLAIN)
const BOOTH_ROOF := Color(0.9, 0.9, 0.97, BridgeKit.PLAIN)
const BOOTH_WOOD := Color(0.5, 0.36, 0.3, BridgeKit.PLAIN)

## the stone viaduct (tools/sculta/stone_viaduct.sculta): whole, ruined;
## its length and its deck's height over the water as modelled
const VIADUCT_GLB := ["res://assets/models/stone_viaduct.glb", "res://assets/models/stone_viaduct_ruined.glb"]
const VIADUCT_LEN := 580.0
const VIADUCT_DECK := 59.0

var mw: MountainWorld
var daynight: DayNight
var built := false
## per site: {"node", "whole", "ruined", "center", "dir", "span", "units", "len"}
var sites: Array[Dictionary] = []
var tris := [0, 0, 0]


func build(p_mw: MountainWorld) -> void:
	mw = p_mw
	for c in get_children():
		c.queue_free()
	sites.clear()
	tris = [0, 0, 0]
	if not mw.valdmark:
		built = true
		return
	var roads := PackedVector4Array()
	for s: Dictionary in SITES:
		var site := _build_site(s)
		sites.append(site)
		if s["type"] != "pont":
			var c: Vector2 = site["center"]
			var d: Vector2 = site["dir"]
			roads.append(Vector4(c.x, c.y, d.x, d.y))
	mw.tmat.set_shader_parameter("siver_roads", roads)
	built = true


## Show the bridge `i` ruined (or whole again).
func set_ruined(i: int, on: bool) -> void:
	if i < 0 or i >= sites.size():
		return
	(sites[i]["whole"] as Node3D).visible = not on
	(sites[i]["ruined"] as Node3D).visible = on


func is_ruined(i: int) -> bool:
	return i >= 0 and i < sites.size() and (sites[i]["ruined"] as Node3D).visible


## The bridge's middle on the deck (world).
func deck_point(i: int) -> Vector3:
	var s: Dictionary = sites[i]
	var c: Vector2 = s["center"]
	return Vector3(c.x, float(s["deck"]), c.y)


# ---------------------------------------------------------------- the site

## The crossing near `grid`: [the middle of the water (xz), the way
## across (xz, unit, from the north bank to the south), the water's width
## there].
func _crossing(grid: Vector2) -> Array:
	var p := Vector2(-32000.0 + grid.x * 640.0, -32000.0 + grid.y * 640.0)
	var wy := mw.water_level(p.x)
	var c0 := p
	var best := INF
	for ix in range(-22, 23):
		for iz in range(-22, 23):
			var q := p + Vector2(ix, iz) * 40.0
			if mw.height_raw(q.x, q.y) < wy - 6.0 and q.distance_to(p) < best:
				best = q.distance_to(p)
				c0 = q
	var ba := 0.0
	var bl := INF
	var lp := 0.0
	var lm := 0.0
	for pass_i in 2:
		var a0 := 0.0 if pass_i == 0 else ba - 3.0
		var a1 := 180.0 if pass_i == 0 else ba + 3.0
		var step := 3.0 if pass_i == 0 else 0.5
		var a := a0
		while a < a1:
			var u := Vector2(sin(deg_to_rad(a)), cos(deg_to_rad(a)))
			var l1 := _to_bank(c0, u)
			var l2 := _to_bank(c0, -u)
			if l1 + l2 < bl:
				bl = l1 + l2
				ba = a
				lp = l1
				lm = l2
			a += step
	var d := Vector2(sin(deg_to_rad(ba)), cos(deg_to_rad(ba)))
	var c := c0 + d * (lp - lm) * 0.5
	if d.y < 0.0:
		d = -d
	return [c, d, bl]


func _to_bank(c: Vector2, u: Vector2) -> float:
	var r := 0.0
	while r < 2500.0 and mw.height_raw(c.x + u.x * r, c.y + u.y * r) < mw.water_level(c.x) + 1.0:
		r += 8.0
	return r


func _build_site(s: Dictionary) -> Dictionary:
	var type: String = s["type"]
	var cr := _crossing(s["grid"])
	var c: Vector2 = cr[0]
	var d: Vector2 = cr[1]
	var span: float = cr[2]
	# (the deck level with the banks: higher over a crossing whose water
	# lies deep in its gorge)
	var deck := BridgeKit.deck_y(type) if type == "pont" else maxf(35.0, MountainWorld.SIVER_CREST - mw.water_level(c.x))
	# Keep the drawing's aspect ratio. Add whole spans to reach each bank.
	var wide := deck / BridgeKit.deck_y(type)
	var n := BridgeKit.units_for(type, (span + 16.0) / wide)
	while type != "pont" and BridgeKit.length(type,n)*wide < span+100.0:
		n += 1
	var length := BridgeKit.length(type, n) * wide
	# A crossing deep in its gorge takes the stone viaduct modelled in
	# Sculta (tools/sculta) instead of the sheet's bridge.
	var viaduct := type == "stone" and deck > VIADUCT_DECK - 4.0
	if viaduct:
		length = maxf(VIADUCT_LEN, span + 120.0)
	var node := Node3D.new()
	node.name = String(s["name"]).capitalize() + "Bridge"
	var xa := Vector3(d.x, 0.0, d.y)
	node.transform = Transform3D(Basis(xa, Vector3.UP, xa.cross(Vector3.UP)), Vector3(c.x, mw.water_level(c.x), c.y))
	add_child(node)
	var mat := BridgeKit.material(type)
	var whole := Node3D.new()
	whole.name = "Whole"
	node.add_child(whole)
	var ruined := Node3D.new()
	ruined.name = "Ruined"
	ruined.visible = false
	node.add_child(ruined)
	# (the ruin in the middle of the river)
	var rn := 1
	if BridgeKit.TYPES[type].has("ruin"):
		var ru: Array = BridgeKit.TYPES[type]["ruin"]
		rn = maxi(1, roundi(float(ru[1] - ru[0]) * BridgeKit.K / BridgeKit.unit_len(type)))
	var ri := maxi(0, (n - rn) / 2)
	if viaduct:
		var vmat := ShaderMaterial.new()
		vmat.shader = preload("res://shaders/stone_viaduct.gdshader")
		vmat.set_shader_parameter("water_y", mw.water_level(c.x))
		mw.set_detail_params(vmat)
		for k in 2:
			var mi := MeshInstance3D.new()
			mi.mesh = _glb_mesh(VIADUCT_GLB[k])
			# (the model's deck at its y = 0, its bed 66 m below; stretched
			# along the bridge to reach both banks)
			mi.position.y = deck
			mi.scale = Vector3(length / VIADUCT_LEN, deck / VIADUCT_DECK, 1.0)
			mi.material_override = vmat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_end = float(LOD_END[2])
			(whole if k == 0 else ruined).add_child(mi)
			if k == 0:
				for l in 3:
					tris[l] += mi.mesh.get_faces().size() / 3
	for l in (0 if viaduct else 3):
		for k in 2:
			var m := BridgeKit.mesh(type, n, -1 if k == 0 else ri, l)
			var mi := MeshInstance3D.new()
			mi.scale = Vector3.ONE * wide
			mi.mesh = m
			mi.material_override = mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_begin = 0.0 if l == 0 else float(LOD_END[l - 1])
			mi.visibility_range_end = float(LOD_END[l])
			(whole if k == 0 else ruined).add_child(mi)
			if k == 0:
				tris[l] += m.surface_get_array_len(0) / 3
	# the approaches: embankments, a barrier and a booth at each end, the
	# AA on the south one
	var ends := _approaches(node, type, length, deck, wide)
	for e in 2:
		_props(node, type, ends[e], e == 1, wide)
	return {"node": node, "whole": whole, "ruined": ruined, "center": c, "dir": d, "span": span,
		"deck": node.position.y + deck, "units": n, "len": length}


## The embankments from the bridge's ends down to the ground: one mesh
## (bridge-local); returns where each ends (local x, -x end first).
func _approaches(node: Node3D, type: String, length: float, yr: float, wide: float) -> Array:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw := BridgeKit.width(type) * wide * 0.5 - 0.4
	var ends := []
	var made_ramp := false
	for sgn: float in [-1.0, 1.0]:
		var x := sgn * length * 0.5
		var prev := []
		var s := 0.0
		while true:
			var lx := x + sgn * s
			var top := yr - s * RAMP
			var g := _ground(node, lx, 0.0)
			if top <= g + 0.2 or s > 600.0:
				break
			var cur := [lx, top, g]
			if prev.size() > 0:
				_ramp_seg(st, prev, cur, hw)
			prev = cur
			s += 8.0
		# (the last bit down to the ground)
		var lx2 := x + sgn * s
		if prev.size() > 0:
			made_ramp = true
			_ramp_seg(st, prev, [lx2, _ground(node, lx2, 0.0) + 0.1, _ground(node, lx2, 0.0)], hw)
		ends.append(lx2)
	if not made_ramp:
		return ends
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = BridgeKit.material(type)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = float(LOD_END[2])
	node.add_child(mi)
	return ends


## The ground's height (bridge-local y) at local (x, z).
func _ground(node: Node3D, x: float, z: float) -> float:
	var w := node.transform * Vector3(x, 0.0, z)
	return mw.height(w.x, w.z) - node.position.y


## One stretch of embankment between two cross-sections [x, top, ground].
func _ramp_seg(st: SurfaceTool, a: Array, b: Array, hw: float) -> void:
	var xa: float = a[0]
	var xb: float = b[0]
	var ta: float = a[1]
	var tb: float = b[1]
	var wa := hw + maxf(ta - float(a[2]), 0.0) * RAMP_SIDE + 2.0
	var wb := hw + maxf(tb - float(b[2]), 0.0) * RAMP_SIDE + 2.0
	var ga := float(a[2]) - 3.0
	var gb := float(b[2]) - 3.0
	_q(st, [Vector3(xa, ta, -hw), Vector3(xb, tb, -hw), Vector3(xb, tb, hw), Vector3(xa, ta, hw)], ROAD)
	for zs: float in [1.0, -1.0]:
		_q(st, [Vector3(xa, ta, hw * zs), Vector3(xb, tb, hw * zs), Vector3(xb, gb, wb * zs), Vector3(xa, ga, wa * zs)], EARTH)


func _q(st: SurfaceTool, p: Array, col: Color, uv: Array = []) -> void:
	for i: int in [0, 1, 2, 0, 2, 3]:
		st.set_color(col)
		st.set_uv(uv[i] if uv.size() == 4 else Vector2.ZERO)
		st.add_vertex(p[i])


## A barrier across the road and the guard booth beside it at the end
## `x` (local); on the south end also two AA positions.
func _props(node: Node3D, type: String, x: float, south: bool, wide: float) -> void:
	var sgn := signf(x)
	var w := BridgeKit.width(type) * wide
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# the barrier: the sheet's drawing, its arm across the road
	var bi := BridgeKit.image("res://assets/bridges/barrier.png")
	var kp := (w + 6.0) / 138.0
	var bx := x + sgn * 4.0
	var gy := _ground(node, bx, 0.0)
	var bw := float(bi.get_width()) * kp
	var bh := float(bi.get_height()) * kp
	var z0 := -w * 0.5 - 3.0 - 12.0 * kp
	_q(st, [Vector3(bx, gy + bh, z0), Vector3(bx, gy + bh, z0 + bw), Vector3(bx, gy - 0.5, z0 + bw), Vector3(bx, gy - 0.5, z0)],
		Color(1, 1, 1, BridgeKit.PROP), [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = BridgeKit.material("barrier")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = float(LOD_END[1])
	node.add_child(mi)
	# the booth: its drawing on its walls, a snowy gable roof
	_booth(node, Vector3(x + sgn * 10.0, 0.0, w * 0.5 + 12.0), kp)
	if south:
		var sh: Shader = preload("res://shaders/airfield_kit.gdshader")
		for zs: float in [-1.0, 1.0]:
			var lp := Vector3(x + sgn * 45.0, 0.0, zs * (w * 0.5 + 45.0))
			lp.y = _ground(node, lp.x, lp.z)
			for l in 3:
				var am := MeshInstance3D.new()
				am.mesh = AirfieldKit.mesh("aa", l)
				am.material_override = AirfieldKit.material("aa", sh)
				am.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				am.position = lp
				am.rotation.y = 0.0 if sgn > 0.0 else PI
				am.visibility_range_begin = 0.0 if l == 0 else float(Airfield.LOD_END[l - 1])
				am.visibility_range_end = float(Airfield.LOD_END[l])
				node.add_child(am)


## The guard booth (bridge-local, `at.y` found on the ground): the sheet's
## wall rows on its four walls (cut out where not drawn), a gable roof.
func _booth(node: Node3D, at: Vector3, kp: float) -> void:
	var im := BridgeKit.image("res://assets/bridges/booth.png")
	var iw := float(im.get_width())
	var ih := float(im.get_height())
	# the walls: columns 4..88, rows 38 (the eave) .. the bottom
	const C0 := 4.0
	const C1 := 88.0
	const EAVE := 38.0
	var hx := (C1 - C0) * kp * 0.5
	var hz := hx * 0.8
	var g := _ground(node, at.x, at.z)
	var y1 := g + (ih - EAVE) * kp
	var y0 := g - 0.5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var uv := [Vector2(C0 / iw, EAVE / ih), Vector2(C1 / iw, EAVE / ih), Vector2(C1 / iw, 1.0), Vector2(C0 / iw, 1.0)]
	var p := Color(1, 1, 1, BridgeKit.PROP)
	var c := Vector3(at.x, 0.0, at.z)
	_q(st, [c + Vector3(-hx, y1, hz), c + Vector3(hx, y1, hz), c + Vector3(hx, y0, hz), c + Vector3(-hx, y0, hz)], p, uv)
	_q(st, [c + Vector3(hx, y1, -hz), c + Vector3(-hx, y1, -hz), c + Vector3(-hx, y0, -hz), c + Vector3(hx, y0, -hz)], p, uv)
	_q(st, [c + Vector3(hx, y1, hz), c + Vector3(hx, y1, -hz), c + Vector3(hx, y0, -hz), c + Vector3(hx, y0, hz)], p, uv)
	_q(st, [c + Vector3(-hx, y1, -hz), c + Vector3(-hx, y1, hz), c + Vector3(-hx, y0, hz), c + Vector3(-hx, y0, -hz)], p, uv)
	# the roof: a gable along x, its overhang as drawn
	var ov := 3.0 * kp * 4.0
	var rh := 26.0 * kp
	var top := c + Vector3(0.0, y1 + rh, 0.0)
	for zs: float in [1.0, -1.0]:
		_q(st, [Vector3(c.x - hx - ov, top.y, c.z), Vector3(c.x + hx + ov, top.y, c.z),
			Vector3(c.x + hx + ov, y1 - 0.6, c.z + zs * (hz + ov)), Vector3(c.x - hx - ov, y1 - 0.6, c.z + zs * (hz + ov))], BOOTH_ROOF)
	for xs: float in [1.0, -1.0]:
		var e := c.x + xs * hx
		_q(st, [Vector3(e, y1, c.z - hz), Vector3(e, y1, c.z + hz), Vector3(e, top.y, c.z), Vector3(e, top.y, c.z)], BOOTH_WOOD)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = BridgeKit.material("booth")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = float(LOD_END[1])
	node.add_child(mi)


func _process(_delta: float) -> void:
	if not built or daynight == null:
		return
	# the lamps: dusk (the sun low in the afternoon) and night
	var e := daynight.sun_elevation()
	var on := 1.0 if daynight.night > 0.3 or (e < 0.2 and daynight.t > 0.5) else 0.0
	for type: String in ["stone", "conc", "truss", "pont"]:
		BridgeKit.material(type).set_shader_parameter("lights", on)


## The first mesh in an imported .glb scene.
static func _glb_mesh(path: String) -> Mesh:
	var root := (load(path) as PackedScene).instantiate()
	var found: Mesh = null
	var stack: Array[Node] = [root]
	while not stack.is_empty() and found == null:
		var nd: Node = stack.pop_back()
		if nd is MeshInstance3D:
			found = (nd as MeshInstance3D).mesh
		stack.append_array(nd.get_children())
	root.free()
	return found
