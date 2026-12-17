extends Node3D
## The painted mountains (assets/painted_mountains: the light pack's meshes
## and atlases as they are) standing on the grassland west of the capital,
## m02 ~1150 m and m03 ~1050 m (their places provisional).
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
## each mountain: its own id, the world x, z of the model's origin, the
## yaw (radians: the front, +z, turned towards the airfield); optionally the
## pack model it shows ("mesh", default its id) and its scale (default SCALE)
const SPECS := [
	{"id": "m02", "site": Vector2(-6500.0, -15000.0), "yaw": 0.37},
	{"id": "m03", "scale": 378.0, "site": Vector2(7000.0, -7500.0), "yaw": 0.02}, # (from tools/mountain_kit; 2.78 units -> ~1050 m)
	# test places on the southern hills west of the capital (not their final places)
	{"id": "m04", "scale": 455.0, "site": Vector2(-4000.0, 17500.0), "yaw": 0.0, "side_foot": 0.24}, # the long ridge: 1.94 units -> ~880 m, 3.5 x 1.9 km (its side pictures end in a grey cut: grass there)
	{"id": "m05", "scale": 350.0, "site": Vector2(2500.0, 16000.0), "yaw": 0.0}, # green, no snow: 1.80 -> ~630 m
	{"id": "m06", "scale": 330.0, "site": Vector2(-3500.0, 11500.0), "yaw": 0.0}, # green, two summits: 1.94 -> ~640 m
	{"id": "m07", "scale": 470.0, "site": Vector2(-3000.0, 23500.0), "yaw": 0.0}, # the second ridge (a pass in the middle): 1.80 -> ~850 m, 3.5 x 2 km
	{"id": "m08", "scale": 560.0, "site": Vector2(3500.0, 24500.0), "yaw": 0.0}, # a snow peak: 1.97 -> ~1100 m
]


static func spec_mesh(spec: Dictionary) -> String:
	return spec.get("mesh", spec["id"])


static func spec_scale(spec: Dictionary) -> float:
	return spec.get("scale", SCALE)


## One mountain: its place and its collision grid (model-local metres,
## aligned with the model): the top of the surface above the model's base
## (-1000 = none); `dists` (out from the outline) only for the offline bake.
class Peak:
	var id := ""
	var mesh := ""
	var scale := 1.0
	var site := Vector2.ZERO
	var yaw := 0.0
	var fw := 0
	var fh := 0
	var f_origin := Vector2.ZERO
	var f_cell := 1.0
	var tops := PackedFloat32Array()
	var dists := PackedFloat32Array()
	var foot := 0.0 # world y of the levelled ground at the foot
	var base_y := 0.0 # world y of the model's base
	var reach := 0.0
	var lods: Array[MeshInstance3D] = []
	var mat: ShaderMaterial

	func to_local2(x: float, z: float) -> Vector2:
		var d := Vector2(x, z) - site
		var c := cos(yaw)
		var s := sin(yaw)
		return Vector2(d.x * c - d.y * s, d.x * s + d.y * c)

	func to_world2(l: Vector2) -> Vector2:
		var c := cos(yaw)
		var s := sin(yaw)
		return site + Vector2(l.x * c + l.y * s, -l.x * s + l.y * c)

	## (top above the base or -1000, distance out from the outline) at a
	## world point; the top the highest of the four cells round it,
	## eased towards the bilinear one (conservative, for the collision)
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
			dd = lerpf(lerpf(dists[i], dists[i + 1], fx), lerpf(dists[i + fw], dists[i + fw + 1], fx), fy)
		if tops[i] > -999.0 and tops[i + 1] > -999.0 and tops[i + fw] > -999.0 and tops[i + fw + 1] > -999.0:
			var b := lerpf(lerpf(tops[i], tops[i + 1], fx), lerpf(tops[i + fw], tops[i + fw + 1], fx), fy)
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
	if meta.is_empty():
		return false
	peaks.clear()
	for spec: Dictionary in SPECS:
		var id: String = spec["id"]
		if not meta.has(id) or not ResourceLoader.exists(DIR + id + "_top.res"):
			return false
		var m: Dictionary = meta[id]
		var p := Peak.new()
		p.id = id
		p.mesh = spec_mesh(spec)
		p.scale = spec_scale(spec)
		p.site = spec["site"]
		p.yaw = spec["yaw"]
		var img: Image = load(DIR + id + "_top.res")
		p.fw = img.get_width()
		p.fh = img.get_height()
		p.tops = img.get_data().to_float32_array()
		p.f_origin = Vector2(m["origin"][0], m["origin"][1])
		p.f_cell = m["cell"]
		p.foot = m.get("foot", 0.0)
		p.base_y = p.foot - SINK
		p.reach = (Vector2(p.fw, p.fh) * p.f_cell * 0.5 + (p.f_origin + Vector2(p.fw, p.fh) * p.f_cell * 0.5).abs()).length()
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


## Blits the offline patch over one of the map's images ("height",
## "detail", "groves"), before it is uploaded and read back for the CPU.
static func patch_map(img: Image, kind: String) -> void:
	var path := DIR + "pad_%s.res" % kind
	if not ENABLED or img == null or not ResourceLoader.exists(path):
		return
	var at: Array = read_meta().get("pad_" + kind, [])
	if at.is_empty():
		return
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
		for spec: Dictionary in SPECS:
			if spec["id"] == p.id:
				m.set_shader_parameter("side_foot", spec.get("side_foot", 0.0))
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
			mi.visibility_range_begin_margin = 150.0 if k > 0 else 0.0
			mi.visibility_range_end_margin = 150.0 if k < 2 else 0.0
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
