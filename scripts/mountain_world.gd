class_name MountainWorld
extends Node3D
## The winter mountain map's world (replaces the islands, city and the
## volumetric clouds while active): a heightmap of snowy ridges around a
## snowed-over valley (shaders/mountain_terrain.gdshader), the sea on a
## coast map (shaders/mountain_water.gdshader) and painted cumulus made of lit sphere
## puffs (shaders/cloud_puff.gdshader). height() is the ground under a point
## for collisions and the AI. The heightmaps are baked offline with droplet
## erosion (tools/bake_mountains.gd -> assets/terrain); a map without a baked
## one is generated (no erosion) and cached in user://cache.

const VERSION := 5
const SIZE := 36000.0
const HN := 1024 # heightmap texels: the shader's normals and shadows
const MESH_N := 512 # terrain mesh quads per side
const WATER_Y := 60.0
## The Valdmark campaign map (MAP_SPEC.md): 80 x 80 km of ground around
## the 64 km battle area, baked by tools/bake_valdmark.gd. Drawn as rings
## of detail around the camera instead of one plane.
const VALDMARK_SIZE := 80000.0
const VALDMARK_HN := 2560 # 31.25 m a texel
const VALDMARK_FN := 1280 # the feature map (river, open water, sea fog)
const VALDMARK_HEIGHT := "res://assets/terrain/valdmark_height.res"
const VALDMARK_FEAT := "res://assets/terrain/valdmark_feat.res"
const VALDMARK_TREES := "res://assets/terrain/valdmark_trees.res" # fir density
## The detail over the 64 km battle area (MAP_SPEC; PROMPT_MAP_STYLE, the
## style of the trial round the Stone Tooth carried over to the whole map):
## DETAIL_N texels a side (7.8 m) of the height's residual against the coarse
## map (R8: metres + 128; the coarse map holds the detail's 4 x 4 means
## there), and the fir groves at half that (L8, 15.6 m: 255 where firs
## stand). Baked by tools/gen_valdmark.py (make_detail).
const VALDMARK_DETAIL := "res://assets/terrain/valdmark_detail.res"
const VALDMARK_GROVES := "res://assets/terrain/valdmark_groves.res"
const DETAIL_N := 8192
const DETAIL_SIZE := 64000.0
const DETAIL_T := DETAIL_SIZE / DETAIL_N
const GROVES_N := DETAIL_N / 2
## The detail fades out with the distance from the eye (the far rings show
## the coarse map, smoothed: no ripple from high up)
const DETAIL_NEAR := 3500.0
const DETAIL_FAR := 6000.0
## The pixel-art ground textures (the user's, docs/art/textures, reduced to
## their real pixel grid, 128 px): shader parameter -> file.
const TEXTURES := {
	"tex_snow": "res://assets/terrain/tex/tex_snow.png",
	"tex_snow_rocks": "res://assets/terrain/tex/tex_snow_rocks.png",
	"tex_cliff": "res://assets/terrain/tex/tex_cliff.png",
	"tex_slope": "res://assets/terrain/tex/tex_slope.png",
	"tex_forest_top": "res://assets/terrain/tex/tex_forest_top.png",
}
## Rings: RING_N cells a side each, the finest RING_S0 apart (the detail's
## texel), each level twice as coarse and twice as wide (1 .. 64 km).
const RING_N := 128
const RING_S0 := 7.8125
const RING_LEVELS := 7
## Valley axis (the river runs along it, towards the sun's azimuth).
const AX := Vector2(-0.5667, -0.8239)

var hmap := PackedFloat32Array()
var terrain: MeshInstance3D
var water: MeshInstance3D
var clouds: MultiMeshInstance3D
var tmat: ShaderMaterial
var _seed := -1
## Coastline x (world units): ocean west of it (the map's left side as the
## blue team flies), none when <= -SIZE.
var coast_x := -1e9
var _built_key := ""
## This map's ground size (world units) and heightmap texels a side.
var size := SIZE
var hn := HN
## The Valdmark map: rings of detail, a feature map, sea fog.
var valdmark := false
var feat_tex: ImageTexture
var trees_img: Image
var trees_tex: ImageTexture
var forest: FirForest
var blocks: RockBlocks
var rocks: RockField
var landmarks: Node3D
const Rail := preload("res://scripts/village_rail.gd")
const Harbour := preload("res://scripts/cold_harbour.gd")
var harbour: Node3D
const Capital := preload("res://scripts/valdmark_capital.gd")
var capital: Capital
## the mountains from the artist's stamps (gen_valdmark.py make_stamps), all
## over Valdmark: their look in the terrain shader from height x to y (m)
const STYLE_H := Vector2(520.0, 760.0)
## The detail (see VALDMARK_DETAIL): residual and groves, row-major, and
## their textures; the coarse map with mipmaps (the valley haze).
var det := PackedByteArray()
var groves := PackedByteArray()
var det_tex: ImageTexture
var groves_tex: ImageTexture
var hmean_tex: ImageTexture
var height_tex: ImageTexture
## Low haze in the valleys (0 clear .. 1), the map's own (missions: clear
## ones set 0); see shaders/valley_mist.gdshaderinc.
var valley_mist := 1.0


## A pixel-art texture with mipmaps (each level a block's average: far away
## the texture turns into its average tone instead of flickering), kept
## lossless (no VRAM compression on pixel art).
static func pixel_texture(path: String) -> ImageTexture:
	var img: Image = (load(path) as Texture2D).get_image()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGB8)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## The detail's square (world x, z): the battle area.
static func detail_rect() -> Rect2:
	return Rect2(-Vector2.ONE * DETAIL_SIZE * 0.5, Vector2.ONE * DETAIL_SIZE)


## The detail's and the haze's shader parameters (the terrain, the firs and
## the rock blocks share them: shaders/valley_mist.gdshaderinc).
func set_detail_params(m: ShaderMaterial) -> void:
	var on := valdmark and det_tex != null
	m.set_shader_parameter("has_det", on)
	m.set_shader_parameter("det_tex", det_tex if on else null)
	m.set_shader_parameter("det_rect", Vector4(-DETAIL_SIZE * 0.5, -DETAIL_SIZE * 0.5, DETAIL_SIZE, float(DETAIL_N)))
	m.set_shader_parameter("det_near", DETAIL_NEAR)
	m.set_shader_parameter("det_far", DETAIL_FAR)
	m.set_shader_parameter("hmean", hmean_tex)
	m.set_shader_parameter("hmean_size", size)
	m.set_shader_parameter("valley_mist", valley_mist if valdmark else 0.0)
var rings: Array[MeshInstance3D] = []


func build(p_seed: int, p_coast_x: float = -1e9, kind: String = "") -> void:
	var key := "%d:%d:%s" % [p_seed, int(p_coast_x), kind]
	if key == _built_key:
		return
	_built_key = key
	_seed = p_seed
	coast_x = p_coast_x
	valdmark = kind == "valdmark"
	var t0 := Time.get_ticks_msec()
	var ht: ImageTexture
	if valdmark:
		size = VALDMARK_SIZE
		hn = VALDMARK_HN
		var img: Image = load(VALDMARK_HEIGHT)
		var cpu := img.duplicate() as Image
		cpu.convert(Image.FORMAT_RF)
		hmap = cpu.get_data().to_float32_array()
		_carve_siver()
		_shape_harbour()
		img = Image.create_from_data(hn, hn, false, Image.FORMAT_RF, hmap.to_byte_array())
		img.convert(Image.FORMAT_RH)
		ht = ImageTexture.create_from_image(img)
		height_tex = ht
		feat_tex = ImageTexture.create_from_image(load(VALDMARK_FEAT))
		trees_img = load(VALDMARK_TREES)
		trees_tex = ImageTexture.create_from_image(trees_img)
		# (with mipmaps: the valley haze reads the mean height round a point)
		var mimg := img.duplicate() as Image
		mimg.generate_mipmaps()
		hmean_tex = ImageTexture.create_from_image(mimg)
		var dimg: Image = load(VALDMARK_DETAIL)
		det = dimg.get_data()
		_shape_siver_banks()
		_harbour_ledge()
		det_tex = ImageTexture.create_from_image(Image.create_from_data(
			DETAIL_N, DETAIL_N, false, dimg.get_format(), det))
		var gimg: Image = load(VALDMARK_GROVES)
		groves = gimg.get_data()
		groves_tex = ImageTexture.create_from_image(gimg)
	else:
		size = SIZE
		hn = HN
		_load_or_make_heightmap()
		var img := Image.create_from_data(HN, HN, false, Image.FORMAT_RF, hmap.to_byte_array())
		ht = ImageTexture.create_from_image(img)
		feat_tex = null
	if terrain == null:
		terrain = MeshInstance3D.new()
		terrain.name = "MountainTerrain"
		var pm := PlaneMesh.new()
		pm.size = Vector2(SIZE, SIZE)
		pm.subdivide_width = MESH_N - 1
		pm.subdivide_depth = MESH_N - 1
		terrain.mesh = pm
		tmat = ShaderMaterial.new()
		tmat.shader = preload("res://shaders/mountain_terrain.gdshader")
		# (the autoload looked up at run time: the offline bake tool loads this
		# script without autoloads)
		tmat.set_shader_parameter("detail", get_node("/root/Stacks").water_nrm_tex)
		tmat.set_shader_parameter("snowline", 1150.0)
		tmat.set_shader_parameter("fields_h", 330.0)
		tmat.set_shader_parameter("k", 1.3)
		tmat.set_shader_parameter("top_h", 4800.0)
		tmat.set_shader_parameter("winter", true)
		terrain.material_override = tmat
		terrain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		terrain.custom_aabb = AABB(Vector3(-SIZE, -200, -SIZE), Vector3(SIZE * 2, 6000, SIZE * 2))
		add_child(terrain)
		water = MeshInstance3D.new()
		water.name = "River"
		water.position.y = WATER_Y
		var wmat := ShaderMaterial.new()
		wmat.shader = preload("res://shaders/mountain_water.gdshader")
		water.material_override = wmat
		water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(water)
	tmat.set_shader_parameter("hmap", ht)
	tmat.set_shader_parameter("size", size)
	tmat.set_shader_parameter("hn", float(hn))
	tmat.set_shader_parameter("has_feat", valdmark)
	tmat.set_shader_parameter("feat", feat_tex)
	tmat.set_shader_parameter("rings", valdmark)
	tmat.set_shader_parameter("style2", valdmark)
	if valdmark:
		for k: String in TEXTURES:
			tmat.set_shader_parameter(k, pixel_texture(TEXTURES[k]))
	set_detail_params(tmat)
	tmat.set_shader_parameter("grove_tex", groves_tex if valdmark else null)
	# the style: everywhere on the map
	tmat.set_shader_parameter("style_rect", Vector4(-1e6, -1e6, 1e6, 1e6))
	# the stamps' mountains (all of Valdmark's): rock on the steep faces and
	# along the aretes, big masses of snow between
	tmat.set_shader_parameter("style_h", STYLE_H if valdmark else Vector2.ZERO)
	tmat.set_shader_parameter("style_fade", 400.0)
	var wm: ShaderMaterial = water.material_override
	wm.set_shader_parameter("hmap", ht)
	wm.set_shader_parameter("size", size)
	wm.set_shader_parameter("has_feat", valdmark)
	wm.set_shader_parameter("berths", PackedVector4Array(Harbour.BERTHS))
	wm.set_shader_parameter("feat", feat_tex)
	if valdmark:
		wm.set_shader_parameter("tex_ice", pixel_texture("res://assets/terrain/tex/tex_ice.png"))
		# MAP_SPEC 14, 15 (tools/gen_valdmark.py ICE_FIELDS), grid cells of 640 m
		wm.set_shader_parameter("ice_fields", Vector4(-32000.0 + 72.0 * 640.0, -32000.0 + 51.5 * 640.0, -32000.0 + 43.0 * 640.0, -32000.0 + 49.5 * 640.0))
	water.mesh = _water_mesh()
	terrain.visible = not valdmark
	if valdmark and rings.is_empty():
		_build_rings()
	for r in rings:
		r.visible = valdmark
	if valdmark and forest == null:
		forest = FirForest.new()
		forest.name = "FirForest"
		forest.process_mode = Node.PROCESS_MODE_ALWAYS # (the free camera pauses the game)
		add_child(forest)
	if forest != null:
		forest.setup(self, detail_rect() if valdmark else Rect2())
	# the rock kit's boulders and rubble at the cliffs' feet, on the sea shore
	# and the plains (RockField; the old box blocks, RockBlocks, no more)
	if valdmark and rocks == null:
		rocks = RockField.new()
		rocks.name = "RockField"
		rocks.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(rocks)
	if rocks != null:
		rocks.setup(self)
	if valdmark and capital == null:
		capital = Capital.new()
		capital.name = "ValdmarkCapital"
		add_child(capital)
	if capital != null:
		capital.visible = valdmark
	if valdmark and harbour == null:
		harbour = Harbour.new()
		harbour.name = "ColdHarbour"
		add_child(harbour)
	if harbour != null:
		harbour.visible = valdmark
	if valdmark and landmarks == null:
		landmarks = preload("res://scripts/north_landmarks.gd").new()
		add_child(landmarks)
	if landmarks != null:
		landmarks.visible = valdmark
	set_fog_zone()
	_build_clouds()
	print("MountainWorld: built in %d ms" % (Time.get_ticks_msec() - t0))


# ------------------------------------------------------------ heightmap

## The sea fog bank (global shader parameters): on while this map is the
## Valdmark one and shown.
func set_fog_zone() -> void:
	var on := valdmark and visible and feat_tex != null
	RenderingServer.global_shader_parameter_set("fog_zone_size", size if on else 0.0)
	if on:
		RenderingServer.global_shader_parameter_set("fog_zone_tex", feat_tex)


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and is_inside_tree():
		set_fog_zone()


# ------------------------------------------------------------ rings of detail

## RING_LEVELS square grids centred on the camera, level L RING_S0 * 2^L
## apart, each with a hole where the finer one lies (level 0 has none).
## All are centred on the same point, snapped to the coarsest spacing, so
## every finer grid's edge lies on the coarser grid's vertices; the odd
## vertices along a grid's outer edge take the average of their two
## neighbours (the shader, `rings`), so no cracks open between levels.
func _build_rings() -> void:
	for l in RING_LEVELS:
		var s := RING_S0 * pow(2.0, l)
		var mi := MeshInstance3D.new()
		mi.name = "TerrainRing%d" % l
		mi.mesh = _ring_mesh(s, l > 0)
		mi.material_override = tmat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.custom_aabb = AABB(Vector3(-size, -600, -size), Vector3(size * 2, 7000, size * 2))
		add_child(mi)
		rings.append(mi)


static func _ring_mesh(s: float, hole: bool) -> ArrayMesh:
	var n := RING_N
	var v := PackedVector3Array()
	var col := PackedColorArray()
	var uv := PackedVector2Array()
	v.resize((n + 1) * (n + 1))
	col.resize(v.size())
	uv.resize(v.size())
	for j in n + 1:
		for i in n + 1:
			# morph flags: r = odd vertex on an edge running along x,
			# g = along z (vertex colours are 8 bit: flags only); the grid
			# spacing goes in UV.x at full precision
			var mx := 1.0 if (j == 0 or j == n) and i % 2 == 1 else 0.0
			var mz := 1.0 if (i == 0 or i == n) and j % 2 == 1 else 0.0
			v[j * (n + 1) + i] = Vector3((i - n * 0.5) * s, 0.0, (j - n * 0.5) * s)
			col[j * (n + 1) + i] = Color(mx, mz, 0.0, 1.0)
			uv[j * (n + 1) + i] = Vector2(s, 0.0)
	var idx := PackedInt32Array()
	var q0 := n / 4
	var q1 := n * 3 / 4
	for j in n:
		for i in n:
			if hole and i >= q0 and i < q1 and j >= q0 and j < q1:
				continue
			var a := j * (n + 1) + i
			idx.append_array([a, a + 1, a + n + 1, a + 1, a + n + 2, a + n + 1])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_COLOR] = col
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


func _process(_delta: float) -> void:
	if not valdmark or rings.is_empty() or not visible:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var step := RING_S0 * pow(2.0, RING_LEVELS - 1)
	var c := Vector3(snappedf(cam.global_position.x, step), 0.0, snappedf(cam.global_position.z, step))
	for r in rings:
		r.position = c


# ------------------------------------------------------------ heightmap

func river_c(a: float) -> float:
	return 1500.0 * sin(a / 3400.0) + 600.0 * sin(a / 1150.0 + 1.0)


## World point from valley coordinates (a along the river, c across it).
func valley_point(a: float, c: float) -> Vector2:
	return AX * a + Vector2(-AX.y, AX.x) * c


func bake_key() -> String:
	return "mountains_v%d_%d%s" % [VERSION, _seed, "" if coast_x <= -SIZE else "_c%d" % int(-coast_x)]


static func asset_path(key: String) -> String:
	return "res://assets/terrain/%s.res" % key


func _load_or_make_heightmap() -> void:
	var key := bake_key()
	if ResourceLoader.exists(asset_path(key)):
		var img = load(asset_path(key))
		if img is Image and img.get_width() == HN:
			hmap = img.get_data().to_float32_array()
			return
	var path := "user://cache/%s.bin" % key
	if FileAccess.file_exists(path):
		var f := FileAccess.open(path, FileAccess.READ)
		if f != null:
			var b := f.get_buffer(HN * HN * 4)
			if b.size() == HN * HN * 4:
				hmap = b.to_float32_array()
				return
	hmap = shape(base_heights(_seed))
	DirAccess.make_dir_recursive_absolute("user://cache")
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_buffer(hmap.to_byte_array())


static func _mass_noise(sd: int) -> Image:
	var mn := FastNoiseLite.new()
	mn.seed = sd + 5
	mn.frequency = 1.0 / 340.0
	mn.fractal_octaves = 2
	return mn.get_image(HN, HN)


## The mountains alone (no valley, river or sea): broad massifs carved by
## warped ridges into sharp crests and pyramidal peaks.
static func base_heights(sd: int) -> PackedFloat32Array:
	var rn := FastNoiseLite.new()
	rn.seed = sd
	rn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	rn.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	rn.fractal_octaves = 6
	rn.frequency = 1.0 / 230.0
	rn.domain_warp_enabled = true
	rn.domain_warp_amplitude = 30.0
	rn.domain_warp_frequency = 1.0 / 300.0
	var ri := rn.get_image(HN, HN)
	var mi := _mass_noise(sd)
	var h := PackedFloat32Array()
	h.resize(HN * HN)
	for y in HN:
		for x in HN:
			var r := ri.get_pixel(x, y).r
			var m := mi.get_pixel(x, y).r
			h[y * HN + x] = 4400.0 * (0.22 + 0.78 * m * m) * pow(r, 1.7)
	return h


## The snowed-over valley (and the sea on a coast map) laid over the
## mountains: the floor flattens, the slopes rise out of it.
func shape(base: PackedFloat32Array) -> PackedFloat32Array:
	var mi := _mass_noise(_seed)
	var out := PackedFloat32Array()
	out.resize(HN * HN)
	for y in HN:
		for x in HN:
			var wx := (x + 0.5) / HN * SIZE - SIZE * 0.5
			var wz := (y + 0.5) / HN * SIZE - SIZE * 0.5
			var m := mi.get_pixel(x, y).r
			var h := base[y * HN + x]
			var a := wx * AX.x + wz * AX.y
			var c := -wx * AX.y + wz * AX.x
			var d := absf(c - river_c(a))
			var valley := smoothstep(200.0, 3800.0, d)
			h = lerpf(105.0 + 50.0 * m, h, valley * valley)
			# no lakes or rivers inland: basins stay above the water
			h = maxf(h, WATER_Y + 25.0 + 30.0 * m)
			if coast_x > -SIZE:
				h = _coast(wx, wz, h, base[y * HN + x], m)
			out[y * HN + x] = h
	return out


## The sea west of coast_x: the mountains run down into it in headlands
## and inlets (the coastline wanders by the broad noise), cliffs where a
## ridge meets the water, a shelf that drops into deep water, a few rocky
## islets offshore.
func _coast(wx: float, wz: float, h: float, hb: float, m: float) -> float:
	var cx := coast_x + 1300.0 * (m - 0.5) * 2.0 + 500.0 * sin(wz / 1900.0) + 350.0 * sin(wz / 640.0 + 2.0)
	var t := (wx - cx) / 900.0 # < 0 at sea
	if t >= 1.0:
		return h
	var land := smoothstep(-0.15, 1.0, t)
	var sea := lerpf(-420.0, 20.0, smoothstep(-2.5, 0.0, t))
	var out := lerpf(sea, h, land)
	if t < 0.0:
		# islets: the highest ridge tops survive offshore
		var isle := (hb / (4400.0 * (0.22 + 0.78 * m * m)) - 0.6) * 2400.0 * smoothstep(-4.0, -0.6, t)
		out = maxf(out, minf(isle, 260.0 * m + 40.0))
	return out


## The detail's residual (metres) at a world point (bilinear), 0 outside
## the battle area.
func detail_res(x: float, z: float) -> float:
	if det.is_empty():
		return 0.0
	var u := (x + DETAIL_SIZE * 0.5) / DETAIL_T - 0.5
	var v := (z + DETAIL_SIZE * 0.5) / DETAIL_T - 0.5
	if u < -0.5 or v < -0.5 or u > DETAIL_N - 0.5 or v > DETAIL_N - 0.5:
		return 0.0
	var x0 := clampi(int(floor(u)), 0, DETAIL_N - 2)
	var y0 := clampi(int(floor(v)), 0, DETAIL_N - 2)
	var fx := clampf(u - x0, 0.0, 1.0)
	var fy := clampf(v - y0, 0.0, 1.0)
	var i := y0 * DETAIL_N + x0
	return lerpf(lerpf(det[i], det[i + 1], fx), lerpf(det[i + DETAIL_N], det[i + DETAIL_N + 1], fx), fy) - 128.0


## Fir grove 0..1 at a world point (bilinear; firs stand over 0.5).
func grove(x: float, z: float) -> float:
	if groves.is_empty():
		return 0.0
	var t := DETAIL_T * 2.0
	var u := (x + DETAIL_SIZE * 0.5) / t - 0.5
	var v := (z + DETAIL_SIZE * 0.5) / t - 0.5
	if u < 0.0 or v < 0.0 or u > GROVES_N - 1 or v > GROVES_N - 1:
		return 0.0
	var x0 := mini(int(u), GROVES_N - 2)
	var y0 := mini(int(v), GROVES_N - 2)
	var fx := u - x0
	var fy := v - y0
	var i := y0 * GROVES_N + x0
	return lerpf(lerpf(groves[i], groves[i + 1], fx), lerpf(groves[i + GROVES_N], groves[i + GROVES_N + 1], fx), fy) / 255.0


const SIVER_CROSSINGS := [0.0, 9600.0, 19200.0]


func water_level(x: float) -> float:
	if not valdmark:
		return WATER_Y
	# Lower the Siver at the three fixed crossings. Keep the pontoon,
	# landing fields and estuary at their authored elevations.
	var drop := 0.0
	for center: float in SIVER_CROSSINGS:
		var dx := absf(x - center)
		if dx < 3350.0:
			drop = 24.0 * (1.0 - smoothstep(900.0, 3350.0, dx))
			break
	return WATER_Y - drop


# The village stands on a low terrace above the docks. Preserve the
# channel and the eastern edge of the quay when shaping the headlands.
func _shape_harbour() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 3458
	noise.frequency = 0.003
	var cell := size / hn
	var centre := Vector2i((Harbour.ORIGIN.x / size + 0.5) * hn, (Harbour.ORIGIN.z / size + 0.5) * hn)
	for row in range(centre.y - 143, centre.y + 32):
		var z := (row + 0.5) * cell - size * 0.5 - Harbour.ORIGIN.z
		for col in range(centre.x, centre.x + 137):
			var x := (col + 0.5) * cell - size * 0.5 - Harbour.ORIGIN.x
			var i := row * hn + col
			var grain := noise.get_noise_2d(x, z)
			var jag := noise.get_noise_2d(x * 4.0, z * 4.0)
			if z > 330.0 and x < 640.0:
				var lip := z - 382.0 + 0.12 * x + 24.0 * grain + 13.0 * jag
				var cape := smoothstep(0.0, 35.0, lip) * smoothstep(38.0, 111.0, x + 36.0 * grain)
				var shelf := 115.0 + grain * 19.0 + jag * 9.0
				hmap[i] = lerpf(hmap[i], maxf(hmap[i], shelf), cape * (1.0 - smoothstep(537.0, 640.0, x)) * (1.0 - smoothstep(589.0, 790.0, z)))
			if z > 810.0 or x < 320.0:
				continue
			var rim := smoothstep(520.0, 698.0, x + 75.0 * grain + jag * 28.0)
			var bench := 165.0 + 14.0 * grain + 5.0 * jag
			var summit := absf(z + 2380.0 + 312.0 * sin(x / 463.0) + 243.0 * grain)
			var spine := maxf(0.0, 1.0 - summit / 1560.0)
			var peak := spine * (438.0 + 248.0 * grain + 82.0 * jag) * smoothstep(775.0, 2080.0, x)
			var spur := absf(z + 1470.0 + 270.0 * sin(x / 321.0) + 188.0 * grain)
			peak += maxf(0.0, 1.0 - spur / 940.0) * (373.0 + 145.0 * grain) * smoothstep(1390.0, 2550.0, x)
			# A second, offset shoulder above the industrial end of the bay.
			var shoulder := absf(z + 312.0 + 265.0 * grain + sin(x / 190.0) * 124.0)
			peak += maxf(0.0, 1.0 - shoulder / 1420.0) * (435.0 + 185.0 * grain) * smoothstep(1250.0, 2650.0, x)
			var blend := rim * maxf(smoothstep(500.0, 665.0, -z), smoothstep(1020.0, 1650.0, x) * (1.0 - smoothstep(150.0, 785.0, z))) * (1.0 - smoothstep(3210.0, 4120.0, x)) * (1.0 - smoothstep(3450.0, 4330.0, -z))
			hmap[i] = lerpf(hmap[i], maxf(hmap[i], bench + peak), blend)
			hmap[i] = lerpf(hmap[i], Harbour.terrace(x), Harbour.terrace_weight(x,z))
			hmap[i] = lerpf(hmap[i], Rail.elevation(z), Rail.weight(x,z))


# Shape the exposed face at detail-map resolution. The upper terrace
# starts west of the first houses and the channel stays clear of the pier.
func _harbour_ledge() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 875
	noise.frequency = 0.006
	var origin := Vector2(Harbour.ORIGIN.x, Harbour.ORIGIN.z)
	var mid := Vector2i((origin + Vector2.ONE * DETAIL_SIZE * 0.5) / DETAIL_T)
	for row in range(mid.y-276, mid.y-62):
		var z := (row+0.5)*DETAIL_T - DETAIL_SIZE*0.5
		var along := origin.y-z
		var fade := smoothstep(590.0, 765.0, along) * (1.0-smoothstep(1640.0,2100.0,along))
		var inlet := noise.get_noise_1d(along)
		var rib := noise.get_noise_1d(along*5.0)
		var rim := 632.0 + 92.0*inlet + 23.0*rib
		for col in range(mid.x+54, mid.x+188):
			var x := (col+0.5)*DETAIL_T - DETAIL_SIZE*0.5
			var grade := Harbour.terrace_weight(x-origin.x, z-origin.y)
			grade = maxf(grade, Rail.weight(x-origin.x,z-origin.y))
			if grade > 0.0:
				var index := row*DETAIL_N+col
				det[index] = roundi(lerpf(det[index], 128.0, grade))
			var d := x-origin.x-rim
			var weight := (1.0-grade) * fade * (1.0-smoothstep(48.0,116.0,absf(d)))
			if weight <= 0.0:
				continue
			var rough := noise.get_noise_2d(x*4.0,z*4.0)
			var gully := smoothstep(0.13,0.52,inlet)
			var face := smoothstep(-21.0 + rough*9.0 - 40.0*gully, 26.0 + rough*18.0 + 44.0*gully, d)
			var crest := 162.0 + 13.0*rib + 9.0*rough - 31.0*gully
			var target := lerpf(39.0, crest, face)
			var i := row*DETAIL_N+col
			var old := _terrain_height(x,z)
			det[i] = clampi(det[i] + roundi((target-old)*weight),0,255)


func _carve_siver() -> void:
	var step := size / hn
	for col in hn:
		var x := (col + 0.5) * step - size * 0.5
		var drop := WATER_Y - water_level(x)
		if drop == 0.0:
			continue
		for row in range(hn / 2 - 180, hn / 2 + 180):
			var i := row * hn + col
			# Keep the submerged profile and cut a narrow face below the snow.
			hmap[i] -= drop * (1.0 - smoothstep(WATER_Y, WATER_Y + 6.0, hmap[i]))


# Follow the wet interval in each column, including the bends between
# crossings. Write the same 7.8 m relief for terrain, trees and collisions.
func _shape_siver_banks() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 713
	noise.frequency = 0.008
	var origins := [640.0, 1280.0, 0.0]
	for k in SIVER_CROSSINGS.size():
		var cx: float = SIVER_CROSSINGS[k]
		var mid := roundi((cx + DETAIL_SIZE * 0.5) / DETAIL_T)
		for col in range(mid - 200, mid + 200):
			var x := (col + 0.5) * DETAIL_T - DETAIL_SIZE * 0.5
			var dx := x - cx
			var level := water_level(x)
			var wet := false
			for j in range(-12, 13):
				var z := float(origins[k]) + j * 125.0
				var y := height(x, z)
				if j > -12 and wet != (y <= level):
					var side := 1.0 if wet else -1.0
					var edge := z if not wet else z - 125.0
					# Bisect from the last wet sample to the dry one.
					var interval := 125.0
					for n in 6:
						interval *= 0.5
						if height(x, edge + side * interval) <= level:
							edge += side * interval
					_siver_profile(col, x, edge, side, dx, level, noise)
				wet = y <= level


func _siver_profile(col: int, x: float, edge: float, side: float, dx: float,
		level: float, noise: FastNoiseLite) -> void:
	var reach := absf(dx)
	var weight := 1.0 - smoothstep(980.0, 1500.0, reach)
	var rough := noise.get_noise_2d(x, edge)
	var spur := noise.get_noise_2d(x * 3.8, edge * 0.5)
	var cliff := maxf(1.0 - smoothstep(175.0, 345.0, reach),
		smoothstep(-0.15, 0.32, rough + 0.18 * spur))
	var start := roundi((edge + DETAIL_SIZE * 0.5) / DETAIL_T - 0.5)
	for j in range(1, 25):
		var row := start + j * int(side)
		var z := (row + 0.5) * DETAIL_T - DETAIL_SIZE * 0.5
		var d := (z - edge) * side
		var old := height(x, z)
		var influence := weight * (1.0 - smoothstep(112.0, 182.0, d))
		var ramp := smoothstep(-8.0, 144.0 + rough * 40.0, d)
		var wall := smoothstep(5.0 + spur * 7.0, 31.0 + spur * 13.0, d)
		var crest := 71.0 + cliff * (5.0 * rough + 6.0 * spur) * smoothstep(40.0, 145.0, reach)
		var target := lerpf(level, crest, lerpf(ramp, wall, cliff))
		var i := row * DETAIL_N + col
		det[i] = clampi(det[i] + roundi((target - old) * influence), 0, 255)


func _water_mesh() -> ArrayMesh:
	var plane := PlaneMesh.new()
	plane.size = Vector2(size, size)
	plane.subdivide_width = 799 if valdmark else 0
	var arrays := plane.get_mesh_arrays()
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in points.size():
		points[i].y = water_level(points[i].x) - WATER_Y
	arrays[Mesh.ARRAY_VERTEX] = points
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Ground height under a world point (bilinear, like the GPU).
func height(x: float, z: float) -> float:
	if hmap.is_empty():
		return 0.0
	if valdmark and x < -9300.0 and x > -10120.0 and Harbour.on_deck(x, z):
		return WATER_Y + Harbour.DECK
	return maxf(_terrain_height(x,z), water_level(x))


# Bilinear terrain before the water clamp, including submerged slopes.
func _terrain_height(x: float, z: float) -> float:
	var u := (x / size + 0.5) * hn - 0.5
	var v := (z / size + 0.5) * hn - 0.5
	var x0 := clampi(int(floor(u)), 0, hn - 2)
	var y0 := clampi(int(floor(v)), 0, hn - 2)
	var fx := clampf(u - x0, 0.0, 1.0)
	var fy := clampf(v - y0, 0.0, 1.0)
	var a := hmap[y0 * hn + x0]
	var b := hmap[y0 * hn + x0 + 1]
	var c := hmap[(y0 + 1) * hn + x0]
	var d := hmap[(y0 + 1) * hn + x0 + 1]
	return lerpf(lerpf(a, b, fx), lerpf(c, d, fx), fy) + detail_res(x, z)


## Is this point open water (sea or river)?
func is_water(x: float, z: float) -> bool:
	return height_raw(x, z) < water_level(x)


## Height without the water clamp (the sea floor under the sea).
func height_raw(x: float, z: float) -> float:
	if hmap.is_empty():
		return 0.0
	if valdmark and x < -9300.0 and x > -10120.0 and Harbour.on_deck(x, z):
		return WATER_Y + Harbour.DECK
	var u := clampi(int((x / size + 0.5) * hn), 0, hn - 1)
	var v := clampi(int((z / size + 0.5) * hn), 0, hn - 1)
	return hmap[v * hn + u] + detail_res(x, z)


# ------------------------------------------------------------ clouds

func _build_clouds() -> void:
	if clouds != null:
		clouds.queue_free()
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed * 7 + 3
	var specs: Array = []
	var spread := 34000.0 if valdmark else 16000.0
	if valdmark:
		_cloud_groups(rng, specs, spread)
	else:
		_cloud_domes(rng, specs, spread)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = QuadMesh.new()
	mm.instance_count = specs.size()
	for i in specs.size():
		var sp: Array = specs[i]
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, sp[0]))
		mm.set_instance_custom_data(i, Color(sp[1], sp[2], sp[4], sp[3]))
	clouds = MultiMeshInstance3D.new()
	clouds.name = "PuffClouds"
	clouds.multimesh = mm
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/cloud_puff.gdshader")
	m.set_shader_parameter("pixel_style", valdmark)
	clouds.material_override = m
	clouds.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	clouds.custom_aabb = AABB(Vector3(-1e6, -1e5, -1e6), Vector3(2e6, 2e5, 2e6))
	add_child(clouds)


## The painted maps' clouds: domes of puffs (`specs`: centre, radius, base,
## height, seed).
func _cloud_domes(rng: RandomNumberGenerator, specs: Array, spread: float) -> void:
	for c in 110:
		var a := rng.randf() * TAU
		var dist := sqrt(rng.randf()) * spread
		var cx := cos(a) * dist
		var cz := sin(a) * dist
		var base := rng.randf_range(1500.0, 3800.0)
		var w := rng.randf_range(260.0, 720.0)
		var hgt := w * rng.randf_range(0.45, 0.8)
		var n := int(w / 14.0)
		for i in n:
			# a dome: bigger puffs low and in the middle, a flat base
			var u := Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1))
			if u.length() > 1.0:
				u = u.normalized() * rng.randf()
			var top := hgt * sqrt(maxf(1.0 - u.length_squared(), 0.0))
			var y := base + rng.randf() * top * 0.85
			var r := lerpf(w * 0.32, w * 0.12, u.length()) * rng.randf_range(0.7, 1.15)
			specs.append([Vector3(cx + u.x * w, y + r * 0.35, cz + u.y * w * 0.7), r, base, hgt, rng.randf()])


## Valdmark's clouds (as the zone concepts): groups of flat banks, uneven,
## of every size, each turned its own way; the shader cuts every puff off
## level at its base.
func _cloud_groups(rng: RandomNumberGenerator, specs: Array, spread: float) -> void:
	for g in 120:
		var a := rng.randf() * TAU
		var dist := sqrt(rng.randf()) * spread
		var gc := Vector2(cos(a), sin(a)) * dist
		var gbase := rng.randf_range(1600.0, 3600.0)
		for c in rng.randi_range(1, 6):
			var cc := gc + Vector2(rng.randf_range(-1800.0, 1800.0), rng.randf_range(-1800.0, 1800.0))
			var base := gbase + rng.randf_range(-150.0, 150.0)
			# mostly small, a few big
			var w := lerpf(150.0, 1100.0, pow(rng.randf(), 2.2))
			# (not too flat: a wide thin bank seen near its base level read as
			# a flat plate)
			var hgt := w * rng.randf_range(0.22, 0.36)
			var rot := rng.randf() * TAU
			var asp := rng.randf_range(0.4, 0.9)
			for i in maxi(int(w / 9.0), 4):
				var u := Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1))
				if u.length() > 1.0:
					u = u.normalized() * rng.randf()
				# a ragged outline: some puffs strung out beyond it
				if rng.randf() < 0.15:
					u *= 1.1
				var top := hgt * sqrt(maxf(1.0 - u.length_squared(), 0.0))
				var r := lerpf(hgt * 0.6, hgt * 0.3, u.length()) * rng.randf_range(0.6, 1.25)
				var o := Vector2(u.x * w, u.y * w * asp).rotated(rot)
				specs.append([Vector3(cc.x + o.x, base + rng.randf() * top * 0.5, cc.y + o.y), maxf(r, 12.0), base, hgt, rng.randf()])
