extends "res://proto/mountain_test/mountain_cast.gd"
## Mountain test, stage 2A: Mount Robson with offline sharpened and eroded
## relief (tools/mountain_test/prepare_detail.py), baked normals and AO,
## warm low sun and cold blue shade, plain colours by height and slope, haze.
## `colored = false` shows the same light on plain grey.

const MESH_RES := 512  # vertices per side over 20 km (~39 m): light for phones

@export var colored := true

var mat: ShaderMaterial


func _ready() -> void:
	if mountain == "weisshorn":
		mountain = "robson_d"
	super()


func _build_env() -> void:
	super()
	var env := world_env.environment
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = load("res://proto/mountain_test/mountain_sky.gdshader")
	env.sky.sky_material = sky_mat
	# shade is lit only by a cold, dim sky colour: the lit and the dark
	# faces differ clearly, and the dark ones are blue
	# ambient from the sky (so it follows the relief: faces turned up get the
	# blue zenith, faces turned down the darker ground), tinted cold
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color = Color(0.36, 0.5, 0.85)
	env.ambient_light_sky_contribution = 0.35
	env.ambient_light_energy = 0.42
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.0
	sun.light_color = Color(1.0, 0.83, 0.62)
	sun.light_energy = 2.6
	# the mesh is ~39 m coarse: without a wide normal bias it shadows itself
	# in blotches wherever the sun grazes a face
	sun.shadow_normal_bias = 6.0
	sun.shadow_bias = 0.1
	# on the right, a little behind the camera, so the faces turned to the
	# camera catch the light on their ribs instead of grazing
	sun_elevation = 22.0
	sun_side = 65.0


func load_mountain(key: String) -> void:
	mountain = key
	var base := "res://assets/mountain_test/" + key
	meta = JSON.parse_string(FileAccess.get_file_as_string(base + ".json"))
	grid = int(meta["grid"])
	size_m = float(meta["size_m"])
	height_m = float(meta["height_m"])
	var raw := FileAccess.get_file_as_bytes(base + ".r16")
	heights.resize(grid * grid)
	for i in grid * grid:
		heights[i] = raw.decode_u16(i * 2) / 65535.0
	var himg := Image.create_from_data(grid, grid, false, Image.FORMAT_RF, heights.to_byte_array())
	mat = ShaderMaterial.new()
	mat.shader = load("res://proto/mountain_test/mountain_2a.gdshader")
	mat.set_shader_parameter("hmap", ImageTexture.create_from_image(himg))
	mat.set_shader_parameter("far_nao", _bake(base + "_far.png"))
	mat.set_shader_parameter("near_nao", _bake(base + "_near.png"))
	mat.set_shader_parameter("height_m", height_m)
	mat.set_shader_parameter("size_m", size_m)
	mat.set_shader_parameter("near_size_m", float(meta["near_size_m"]))
	mat.set_shader_parameter("colored", colored)
	var pm := PlaneMesh.new()
	pm.size = Vector2(size_m, size_m)
	pm.subdivide_width = MESH_RES - 2
	pm.subdivide_depth = MESH_RES - 2
	if terrain == null:
		terrain = MeshInstance3D.new()
		add_child(terrain)
	terrain.mesh = pm
	terrain.material_override = mat
	terrain.custom_aabb = AABB(Vector3(-size_m / 2, 0, -size_m / 2), Vector3(size_m, height_m, size_m))
	summit = Vector3(0, height_at(0, 0), 0)


func set_colored(on: bool) -> void:
	colored = on
	if mat:
		mat.set_shader_parameter("colored", on)


## Baked RGBA map with mipmaps (the 5 m detail would shimmer at a distance
## without them).
func _bake(path: String) -> ImageTexture:
	var img := Image.load_from_file(ProjectSettings.globalize_path(path))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)
