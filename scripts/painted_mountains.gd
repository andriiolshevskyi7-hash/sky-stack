extends Node3D
## The painted mountains (assets/painted_mountains: the light pack's meshes
## and atlases as they are): m02 and m03 in the north (their places
## provisional), the chain along the south edge (SPECS); each model shown
## in several places, turned and sized apart.
## Their shape is never touched:
## - three LODs each, the pack's own (24k / 8k / 2.5k triangles), both UVs
##   and the vertex colour kept (tools/mountain_test/build_painted_mountains.gd);
## - the pack's material (src/mountain_light.gdshader: the picture chosen in
##   the atlas by the camera's direction in the model's own frame) with the
##   painted grass at the foot and the game's aerial haze and valley mist
##   (shaders/painted_mountain.gdshader);
## - the ground round them: the map's height, detail and groves patched by
##   the offline bake (levelled under each mountain, its skirt sunk into the
##   ground, an uneven ring of foothills 100-350 m, the forest on them
##   thinning upwards, no farmland next to the rock);
## - the collision: each mountain's top over a ~16 m grid, maxed into
##   MountainWorld.height() (the planes crash on them).
const DIR := "res://assets/painted_mountains/"
const ENABLED := true
const SCALE := 455.0 # model units -> metres (the default; m02 ~1150 m)
const SINK := 10.0 # metres a model's base (y 0) stands below the levelled ground
const PAD := 1800.0 # metres over which the foothills blend back into the map
const LOD_ENDS := [4000.0, 8000.0] # LOD0 to LOD1, LOD1 to LOD2 (from the centre)
const CONTRAST := 1.18 # the painting's contrast round its middle grey (1 = as painted)
const SATURATION := 1.08
## each mountain: its own id, the pack model it shows ("mesh", default its
## id), the world x, z of the model's origin, the yaw (radians: the front,
## +z, turned towards where the player mostly sees it from) and its scale
## (default SCALE); a model stands in several places, turned and sized apart
const SPECS := [
	# the north (provisional places, not yet laid out)
	{"id": "m02", "site": Vector2(-6500.0, -15000.0), "yaw": 0.37},
	{"id": "m03", "scale": 378.0, "site": Vector2(7000.0, -7500.0), "yaw": 0.02}, # (from tools/mountain_kit; 2.78 units -> ~1050 m)
	# the south, a first try (docs/mountains/south_layout.png): a chain along
	# the battle area's south edge (grid y 100), the fronts turned north, with
	# three passes (grid x ~47, 62 south of our airfield, 81); lower green
	# mountains in front of it, off the runways' approaches
	{"id": "s_w1", "mesh": "m02", "scale": 430.0, "site": Vector2(-8562.6, 29737.6), "yaw": 2.64}, # snow ~1090 m by the sea
	{"id": "s_w2", "mesh": "m07", "scale": 470.0, "site": Vector2(-5046.4, 32514.1), "yaw": 3.39}, # ridge ~850 m
	{"id": "g_w1", "mesh": "m06", "scale": 320.0, "site": Vector2(-5936.4, 24470.5), "yaw": 3.84}, # green ~620 m
	{"id": "g_w2", "mesh": "m06", "scale": 300.0, "site": Vector2(-4040.7, 16876.6), "yaw": 2.74}, # green ~580 m
	{"id": "g_m1", "mesh": "m05", "scale": 340.0, "site": Vector2(183.8, 25508.6), "yaw": 3.64}, # green ~610 m
	{"id": "s_m1", "mesh": "m08", "scale": 540.0, "site": Vector2(3459.7, 30055.7), "yaw": 2.84}, # snow ~1060 m
	{"id": "s_e1", "mesh": "m04", "scale": 455.0, "site": Vector2(12049.6, 29458.2), "yaw": 3.04}, # ridge ~880 m
	{"id": "s_e2", "mesh": "m03", "scale": 400.0, "site": Vector2(16298.0, 32665.7), "yaw": 4.04}, # snow ~1110 m
	{"id": "g_e1", "mesh": "m06", "scale": 310.0, "site": Vector2(13639.8, 25469.7), "yaw": 4.14}, # green ~600 m
	{"id": "g_e2", "mesh": "m05", "scale": 330.0, "site": Vector2(15742.3, 18222.8), "yaw": 2.54}, # green ~590 m
	{"id": "s_f1", "mesh": "m08", "scale": 590.0, "site": Vector2(24573.7, 30745.5), "yaw": 3.59}, # snow ~1160 m
	{"id": "s_f2", "mesh": "m07", "scale": 450.0, "site": Vector2(28275.0, 28278.2), "yaw": 2.94}, # ridge ~810 m
	{"id": "g_f1", "mesh": "m05", "scale": 360.0, "site": Vector2(28071.3, 23521.0), "yaw": 5.14}, # green ~650 m
	{"id": "s_f3", "mesh": "m02", "scale": 480.0, "site": Vector2(32639.0, 32870.1), "yaw": 3.94}, # snow ~1220 m past the corner
	# the low rocky ridge (m10, ~400-500 m) joining the big ones, off the passes
	{"id": "r_1", "mesh": "m10", "scale": 330.0, "site": Vector2(9920.0, 30720.0), "yaw": 3.04}, # east wall of the airfield's pass
	{"id": "r_2", "mesh": "m10", "scale": 360.0, "site": Vector2(16320.0, 29120.0), "yaw": 3.34}, # between the ridge m04 and the snow m03
	{"id": "r_3", "mesh": "m10", "scale": 310.0, "site": Vector2(-9600.0, 25920.0), "yaw": 2.84}, # by the sea, in front of the west snow peak
	{"id": "r_4", "mesh": "m10", "scale": 340.0, "site": Vector2(29760.0, 28800.0), "yaw": 3.74}, # joining the east ridge to the corner peak
	# the row behind, past the edge (seen, never reached): the chain unbroken
	# from afar, a peak at the end of each pass
	{"id": "b_1", "mesh": "m08", "scale": 520.0, "site": Vector2(-6101.7, 35258.7), "yaw": 4.44}, # snow ~1020 m
	{"id": "b_2", "mesh": "m11", "scale": 500.0, "site": Vector2(-341.1, 34851.4), "yaw": 3.14}, # the sharp horn ~1330 m at the end of the west pass
	{"id": "b_3", "mesh": "m09", "scale": 630.0, "site": Vector2(7722.5, 34914.6), "yaw": 3.24}, # the wide snow massif ~1100 m, 4.5 km, behind the airfield's pass
	{"id": "b_4", "mesh": "m11", "scale": 460.0, "site": Vector2(13114.1, 34172.8), "yaw": 2.14}, # the sharp horn ~1220 m
	{"id": "b_5", "mesh": "m04", "scale": 480.0, "site": Vector2(20370.5, 34924.1), "yaw": 3.26}, # ridge ~930 m
	{"id": "b_6", "mesh": "m03", "scale": 430.0, "site": Vector2(27220.3, 34590.1), "yaw": 5.34}, # snow ~1200 m
]
## a model's side pictures ending in a grey cut: that much of its height
## in grass there too
const SIDE_FOOT := {"m04": 0.24}


static func spec_mesh(spec: Dictionary) -> String:
	return spec.get("mesh", spec["id"])


static func spec_scale(spec: Dictionary) -> float:
	return spec.get("scale", SCALE)


## One mountain: its place and its collision grid, its model's (model
## units, aligned with the model: the top of the surface above the model's
## base, -1000 = none; shared by every mountain showing that model), read
## in metres through its scale; `dists` (out from the outline, model units)
## only for the offline bake.
class Peak:
	var id := ""
	var mesh := ""
	var scale := 1.0
	var site := Vector2.ZERO
	var yaw := 0.0
	var fw := 0
	var fh := 0
	var f_origin := Vector2.ZERO # metres
	var f_cell := 1.0 # metres
	var tops := PackedFloat32Array() # model units
	var dists := PackedFloat32Array() # model units
	var foot := 0.0 # world y of the levelled ground at the foot
	var base_y := 0.0 # world y of the model's base
	var reach := 0.0
	var lods: Array[MeshInstance3D] = []
	var mat: ShaderMaterial

	func set_grid(img: Image, origin_u: Vector2, cell_u: float) -> void:
		fw = img.get_width()
		fh = img.get_height()
		tops = img.get_data().to_float32_array()
		f_origin = origin_u * scale
		f_cell = cell_u * scale
		reach = (Vector2(fw, fh) * f_cell * 0.5 + (f_origin + Vector2(fw, fh) * f_cell * 0.5).abs()).length()

	func to_local2(x: float, z: float) -> Vector2:
		var d := Vector2(x, z) - site
		var c := cos(yaw)
		var s := sin(yaw)
		return Vector2(d.x * c - d.y * s, d.x * s + d.y * c)

	func to_world2(l: Vector2) -> Vector2:
		var c := cos(yaw)
		var s := sin(yaw)
		return site + Vector2(l.x * c + l.y * s, -l.x * s + l.y * c)

	## (top above the base in metres or -1000, distance out from the outline
	## in metres) at a world point; the top the highest of the four cells
	## round it, eased towards the bilinear one (conservative, for the
	## collision)
	func sample(x: float, z: float) -> Vector2:
		var l := to_local2(x, z)
		var u := (l.x - f_origin.x) / f_cell
		var v := (l.y - f_origin.y) / f_cell
		if u < 0.0 or v < 0.0 or u > fw - 1.001 or v > fh - 1.001:
			return Vector2(-1000.0, 1e9)
		var x0 := int(u)
		var y0 := int(v)
		var fx := u - x0
		var fy := v - y0
		var i := y0 * fw + x0
		var t := maxf(maxf(tops[i], tops[i + 1]), maxf(tops[i + fw], tops[i + fw + 1]))
		var dd := 1e9
		if not dists.is_empty():
			dd = lerpf(lerpf(dists[i], dists[i + 1], fx), lerpf(dists[i + fw], dists[i + fw + 1], fx), fy) * scale
		if t <= -999.0:
			return Vector2(-1000.0, dd)
		t *= scale
		if tops[i] > -999.0 and tops[i + 1] > -999.0 and tops[i + fw] > -999.0 and tops[i + fw + 1] > -999.0:
			var b := lerpf(lerpf(tops[i], tops[i + 1], fx), lerpf(tops[i + fw], tops[i + fw + 1], fx), fy) * scale
			t = minf(t, b + 0.5 * (t - b) + 4.0)
		return Vector2(t, dd)

	## The surface's world height at a point (-INF off the mountain).
	func top(x: float, z: float) -> float:
		if absf(x - site.x) > reach or absf(z - site.y) > reach:
			return -INF
		var s := sample(x, z)
		return -INF if s.x <= -999.0 else base_y + s.x


var peaks: Array[Peak] = []
var meta := {}


static func read_meta() -> Dictionary:
	var path := DIR + "painted_mountains.json"
	if not FileAccess.file_exists(path):
		return {}
	return JSON.parse_string(FileAccess.get_file_as_string(path))


## The mountains' places and collision grids (false: not baked yet).
func load_fields() -> bool:
	meta = read_meta()
	if meta.is_empty() or not meta.has("mesh"):
		return false
	peaks.clear()
	var grids := {}
	for spec: Dictionary in SPECS:
		var id: String = spec["id"]
		var mid := spec_mesh(spec)
		if not meta["mesh"].has(mid) or not meta["foot"].has(id) or not ResourceLoader.exists(DIR + mid + "_top.res"):
			return false
		if not grids.has(mid):
			grids[mid] = load(DIR + mid + "_top.res")
		var m: Dictionary = meta["mesh"][mid]
		var p := Peak.new()
		p.id = id
		p.mesh = mid
		p.scale = spec_scale(spec)
		p.site = spec["site"]
		p.yaw = spec["yaw"]
		p.set_grid(grids[mid], Vector2(m["origin"][0], m["origin"][1]), m["cell"])
		p.foot = meta["foot"][id]
		p.base_y = p.foot - SINK
		peaks.append(p)
	return true


## The highest mountain surface at a world point (-INF off them all).
func top(x: float, z: float) -> float:
	var h := -INF
	for p in peaks:
		h = maxf(h, p.top(x, z))
	return h


## Is a world point within `r` metres of a mountain's site?
static func near_site(p: Vector2, r: float) -> bool:
	if not ENABLED:
		return false
	for spec: Dictionary in SPECS:
		if p.distance_to(spec["site"]) < r:
			return true
	return false


## The no-farmland rings round the rock for the terrain shader (x, z, r0, r1).
func no_fields() -> Array:
	var out := []
	for v in meta.get("no_fields", []):
		out.append(Vector4(v[0], v[1], v[2], v[3]))
	return out


## Blits the offline patches over one of the map's images ("height",
## "detail", "groves"), before it is uploaded and read back for the CPU
## (one patch for each group of mountains standing together).
static func patch_map(img: Image, kind: String) -> void:
	if not ENABLED or img == null:
		return
	var pads: Array = read_meta().get("pads", [])
	for i in pads.size():
		var path := DIR + "pad_%s_%d.res" % [kind, i]
		if not ResourceLoader.exists(path):
			continue
		var at: Array = pads[i][kind]
		var patch: Image = load(path)
		if patch.get_format() != img.get_format():
			patch = patch.duplicate()
			patch.convert(img.get_format())
		img.blit_rect(patch, Rect2i(Vector2i.ZERO, patch.get_size()), Vector2i(int(at[0]), int(at[1])))


func build(mw: Node3D) -> void:
	var shader := preload("res://shaders/painted_mountain.gdshader")
	for p in peaks:
		var k_s := p.scale / SCALE
		var ranges := [0.0, LOD_ENDS[0] * k_s, LOD_ENDS[1] * k_s, 0.0]
		var m := ShaderMaterial.new()
		m.shader = shader
		# (as imported: VRAM-compressed with mipmaps, ASTC 4x4 on the phone;
		# never decompressed, 4096 raw would take ~90 MB a mountain)
		m.set_shader_parameter("atlas", load(DIR + p.mesh + "_atlas.jpg"))
		# (the foot in the ground's own painted meadows, the same textures
		# at the same world scale as the terrain, so the two meet unseen)
		m.set_shader_parameter("tex_meadow_sun", mw.tmat.get_shader_parameter("tex_meadow_sun"))
		m.set_shader_parameter("tex_meadow_shade", mw.tmat.get_shader_parameter("tex_meadow_shade"))
		m.set_shader_parameter("contrast", CONTRAST)
		m.set_shader_parameter("saturation", SATURATION)
		# (the bottom of the model in the ground's sunny meadow; "side_foot":
		# that much of its height in the side picture too)
		var lod0: Mesh = load(DIR + "%s_lod0.res" % p.mesh)
		m.set_shader_parameter("model_h", lod0.get_aabb().end.y)
		m.set_shader_parameter("side_foot", SIDE_FOOT.get(p.mesh, 0.0))
		mw.set_detail_params(m)
		p.mat = m
		for k in 3:
			var mi := MeshInstance3D.new()
			mi.name = "%s_LOD%d" % [p.id, k]
			mi.mesh = load(DIR + "%s_lod%d.res" % [p.mesh, k])
			mi.material_override = m
			mi.position = Vector3(p.site.x, p.base_y, p.site.y)
			mi.rotation.y = p.yaw
			mi.scale = Vector3.ONE * p.scale
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_begin = ranges[k]
			mi.visibility_range_end = ranges[k + 1]
			# (no margins: with them, a camera starting inside the margin of a
			# switch found both LODs hidden, the mountain gone)
			add_child(mi)
			p.lods.append(mi)


## The camera in each model's frame for the picture choice, once a frame
## (the pack inverted MODEL_MATRIX in every vertex).
func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	for p in peaks:
		if not p.lods.is_empty():
			p.mat.set_shader_parameter("cam_model", p.lods[0].global_transform.affine_inverse() * cam.global_position)


func triangles() -> Dictionary:
	var out := {}
	for p in peaks:
		var t := []
		for mi in p.lods:
			var n := 0
			for s in mi.mesh.get_surface_count():
				n += (mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
			t.append(n)
		out[p.id] = t
	return out
