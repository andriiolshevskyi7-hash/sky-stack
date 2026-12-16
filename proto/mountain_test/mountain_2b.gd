extends "res://proto/mountain_test/mountain_swiss.gd"
## Mountain test, stage 2B: Bietschhorn with the painted textures
## (assets/mountain_test/tex: rock_cliff, grass_meadow, snow_soft), snow on
## the upper third, rock on the steep, grass low; warm side sun, blue shade
## with detail in it, the game's painted sky and haze of its colour.

const TEX := "res://assets/mountain_test/tex/"
const VALLEY_ABS := 1500.0   # valley floor round the mountain, metres a.s.l.
const TREELINE_ABS := 2300.0
# the sky's horizon haze (painted_horizon rim_haze .54 .77 .84, sRGB) in
# linear, times the sky energy: the far terrain fades exactly into it
const SKY_ENERGY := 1.15
var rim := Color(0.54, 0.77, 0.84).srgb_to_linear()
var haze_far := Vector3(rim.r, rim.g, rim.b) * SKY_ENERGY
var haze_near := Vector3(0.30, 0.42, 0.62)


func _build_env() -> void:
	super()
	var env := world_env.environment
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = load("res://proto/mountain_test/mountain_2b_sky.gdshader")
	sky_mat.set_shader_parameter("alpine_sky", _tex("res://assets/style/alpine_sky.png", false))
	sky_mat.set_shader_parameter("rim_haze", haze_far)
	sky_mat.set_shader_parameter("energy", SKY_ENERGY)
	env.sky.sky_material = sky_mat
	# no burn-out: a softer warm sun; shade blue but bright enough to keep
	# its detail
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.9
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color = Color(0.42, 0.56, 0.85)
	env.ambient_light_sky_contribution = 0.4
	env.ambient_light_energy = 0.8
	sun.light_color = Color(1.0, 0.86, 0.68)
	sun.light_energy = 2.0
	sun_elevation = 24.0
	sun_side = 80.0
	cam_lift = 300.0
	cam_dmin = 4000.0
	cam_dmax = 9000.0


func load_mountain(key: String) -> void:
	super(key)
	var base := "res://assets/mountain_test/" + key
	var b := float(meta["base_m"])
	var ex := float(meta["exaggeration"])
	var top := float(meta["summit_m"])
	var snow_abs := top - (top - VALLEY_ABS) / 3.0  # the upper third
	var common := {
		"tex_rock": _tex(TEX + "rock_cliff.jpg"),
		"tex_grass": _tex(TEX + "grass_meadow.jpg"),
		"tex_snow": _tex(TEX + "snow_soft.jpg"),
		"snowline": (snow_abs - b) * ex,
		"treeline": (TREELINE_ABS - b) * ex,
		"haze_near": haze_near,
		"haze_far": haze_far,
		"valley_top": (VALLEY_ABS + 400.0 - b) * ex,
	}
	var fm: ShaderMaterial = terrain.material_override
	fm.shader = load("res://proto/mountain_test/mountain_2b_far.gdshader")
	var nm: ShaderMaterial = near_mi.material_override
	nm.shader = load("res://proto/mountain_test/mountain_2b_near.gdshader")
	nm.set_shader_parameter("zone", _tex(base + "_near_zone.png", false))
	for k in common:
		fm.set_shader_parameter(k, common[k])
		nm.set_shader_parameter(k, common[k])


func _tex(path: String, mips := true) -> ImageTexture:
	var img := Image.load_from_file(ProjectSettings.globalize_path(path))
	if mips:
		img.generate_mipmaps()
	return ImageTexture.create_from_image(img)
