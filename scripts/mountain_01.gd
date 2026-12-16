extends Node3D
## mountain_01 v3: the supplied painted mountain (assets/mountain_01, the
## pack's mesh and textures as they are), standing on the grassland west of
## the capital, ~2000 m high. Its shape is never touched:
## - three LODs (LOD0 = the pack's geometry; LOD1/LOD2 = Godot's
##   meshoptimizer chain, borders locked: tools/mountain_test/build_mountain_01.gd),
##   both UVs and all four vertex colour channels kept;
## - the pack's material (mountain_v3.gdshader: the picture chosen by the
##   camera's direction in the model's own frame, rock detail, the ground's
##   grass at the foot) plus the game's aerial haze and valley mist
##   (shaders/mountain_01.gdshader);
## - the ground round it: the map's height, detail and groves patched by the
##   offline bake (levelled under the mountain, its skirt sunk into the
##   ground, an uneven ring of foothills 100-350 m, the forest on them
##   thinning upwards, no farmland next to the rock);
## - the collision: the mountain's top over a ~17 m grid, maxed into
##   MountainWorld.height() (the planes crash on it).
const DIR := "res://assets/mountain_01/"
const ENABLED := true
const SITE := Vector2(-5000.0, -6500.0) # world x, z of the model's origin
const YAW := 0.42 # radians: the front (+z, tex_front) turned towards the airfield
const SCALE := 910.0 # model units -> metres (2.196 units high -> ~2000 m)
const SINK := 10.0 # metres the model's base (y 0) stands below the levelled ground
const PAD := 2800.0 # metres over which the foothills blend back into the map
const LOD_ENDS := [6500.0, 13000.0] # LOD0 to LOD1, LOD1 to LOD2 (from the centre)
const PARTS := {
	"back_left": ["tex_back", "tex_left"], "back_right": ["tex_back", "tex_right"],
	"front_left": ["tex_front", "tex_left"], "front_right": ["tex_front", "tex_right"],
}
## the grass's tint (shaders/mountain_01.gdshader), matched to the ground
## round the foot
const GRASS_TINT := Color(0.74, 0.81, 1.0)

## the collision grid (model-local metres, aligned with the model): the top
## of the surface above the model's base (-1000 = no mountain); `dists`
## (the distance out from the outline) only for the offline bake
var fw := 0
var fh := 0
var f_origin := Vector2.ZERO
var f_cell := 1.0
var tops := PackedFloat32Array()
var dists := PackedFloat32Array()
var meta := {}
var foot := 0.0 # world y of the levelled ground at the foot
var base_y := 0.0 # world y of the model's base
var reach := 0.0 # the grid's radius from SITE
var lods: Array[MeshInstance3D] = []
var mats: Array[ShaderMaterial] = []


func load_field() -> bool:
	if not ResourceLoader.exists(DIR + "mountain_01_top.res"):
		return false
	var img: Image = load(DIR + "mountain_01_top.res")
	meta = JSON.parse_string(FileAccess.get_file_as_string(DIR + "mountain_01_site.json"))
	fw = img.get_width()
	fh = img.get_height()
	tops = img.get_data().to_float32_array()
	f_origin = Vector2(meta["origin"][0], meta["origin"][1])
	f_cell = meta["cell"]
	foot = meta.get("foot", 0.0)
	base_y = foot - SINK
	reach = (Vector2(fw, fh) * f_cell * 0.5 + (f_origin + Vector2(fw, fh) * f_cell * 0.5).abs()).length()
	return true


## world x, z -> the model's local x, z (metres)
static func to_local2(x: float, z: float) -> Vector2:
	var d := Vector2(x, z) - SITE
	var c := cos(YAW)
	var s := sin(YAW)
	return Vector2(d.x * c - d.y * s, d.x * s + d.y * c)


static func to_world2(l: Vector2) -> Vector2:
	var c := cos(YAW)
	var s := sin(YAW)
	return SITE + Vector2(l.x * c + l.y * s, -l.x * s + l.y * c)


## (top above the base or -1000, distance out from the outline) at a world
## point; the top: the highest of the four cells round it (conservative,
## for the collision), the distance bilinear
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
	if t > -999.0 and tops[i] > -999.0 and tops[i + 1] > -999.0 and tops[i + fw] > -999.0 and tops[i + fw + 1] > -999.0:
		# (all four on the mountain: bilinear, then lifted by the cell's
		# spread so a ridge between the samples is never under-cut)
		var b := lerpf(lerpf(tops[i], tops[i + 1], fx), lerpf(tops[i + fw], tops[i + fw + 1], fx), fy)
		t = minf(t, b + 0.5 * (t - b) + 4.0)
	return Vector2(t, dd)


## The mountain's surface height at a world point (-INF off it).
func top(x: float, z: float) -> float:
	if absf(x - SITE.x) > reach or absf(z - SITE.y) > reach:
		return -INF
	var s := sample(x, z)
	if s.x <= -999.0:
		return -INF
	return base_y + s.x


## Blits the offline patch over one of the map's images ("height",
## "detail", "groves"), before it is uploaded and read back for the CPU.
static func patch_map(img: Image, kind: String) -> void:
	var path := DIR + "mountain_01_pad_%s.res" % kind
	if not ENABLED or img == null or not ResourceLoader.exists(path):
		return
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "mountain_01_site.json"))
	var at: Array = meta["pad_" + kind]
	var patch: Image = load(path)
	if patch.get_format() != img.get_format():
		patch = patch.duplicate()
		patch.convert(img.get_format())
	img.blit_rect(patch, Rect2i(Vector2i.ZERO, patch.get_size()), Vector2i(int(at[0]), int(at[1])))


func build(mw: Node3D) -> void:
	var tex := {}
	for t in ["tex_front", "tex_back", "tex_left", "tex_right"]:
		tex[t] = MountainWorld.ground_texture(DIR + t + ".jpg")
	var detail := MountainWorld.ground_texture(DIR + "rock_detail.png")
	var grass := MountainWorld.ground_texture(DIR + "grass_tile.png")
	var meshes: Array[ArrayMesh] = []
	for k in 3:
		meshes.append(load(DIR + "mountain_01_lod%d.res" % k))
	var shader := preload("res://shaders/mountain_01.gdshader")
	for s in meshes[0].get_surface_count():
		var part := meshes[0].surface_get_name(s)
		var m := ShaderMaterial.new()
		m.shader = shader
		m.set_shader_parameter("tex_main", tex[PARTS[part][0]])
		m.set_shader_parameter("tex_side", tex[PARTS[part][1]])
		m.set_shader_parameter("tex_detail", detail)
		m.set_shader_parameter("tex_grass", grass)
		m.set_shader_parameter("grass_tint", Vector3(GRASS_TINT.r, GRASS_TINT.g, GRASS_TINT.b))
		mw.set_detail_params(m)
		mats.append(m)
	var ranges := [0.0, LOD_ENDS[0], LOD_ENDS[1], 0.0]
	for k in 3:
		var mi := MeshInstance3D.new()
		mi.name = "Mountain01_LOD%d" % k
		mi.mesh = meshes[k]
		for s in meshes[k].get_surface_count():
			mi.set_surface_override_material(s, mats[s])
		mi.position = Vector3(SITE.x, base_y, SITE.y)
		mi.rotation.y = YAW
		mi.scale = Vector3.ONE * SCALE
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_begin = ranges[k]
		mi.visibility_range_end = ranges[k + 1]
		mi.visibility_range_begin_margin = 150.0 if k > 0 else 0.0
		mi.visibility_range_end_margin = 150.0 if k < 2 else 0.0
		add_child(mi)
		lods.append(mi)


## The ground's grass as a tile (tex_grass; baked by the tool into
## grass_tile.png): the terrain shader's meadow
## (shaders/mountain_terrain.gdshader: emerald to lime in broad drifts,
## a wash of lighter and darker patches, short brush strokes), periodic.
static func grass_texture() -> ImageTexture:
	const N := 256
	var img := Image.create(N, N, false, Image.FORMAT_RGB8)
	var lit_a := Color(0.34, 0.60, 0.21)
	var lit_b := Color(0.58, 0.71, 0.27)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var ph := []
	for i in 12:
		ph.append(rng.randf() * TAU)
	for y in N:
		for x in N:
			var u := TAU * x / N
			var v := TAU * y / N
			var broad := 0.5 + 0.25 * sin(u + ph[0]) * cos(v + ph[1]) + 0.25 * sin(2.0 * u + v + ph[2])
			var wash := 0.5 + 0.2 * sin(5.0 * u + ph[3]) * sin(4.0 * v + ph[4]) + 0.15 * sin(9.0 * u - 7.0 * v + ph[5])
			var blade := sin(37.0 * u + 3.0 * sin(5.0 * v + ph[6]) + ph[7]) * sin(23.0 * v + 2.0 * sin(7.0 * u) + ph[8])
			var c := lit_a.lerp(lit_b, smoothstep(0.3, 0.8, broad))
			c = c * (0.9 + 0.2 * wash) + Color(0.06, 0.05, 0.0) * (0.6 * blade)
			img.set_pixel(x, y, c.clamp())
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func triangles() -> Array:
	var out := []
	for mi in lods:
		var n := 0
		for s in mi.mesh.get_surface_count():
			n += (mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		out.append(n)
	return out
