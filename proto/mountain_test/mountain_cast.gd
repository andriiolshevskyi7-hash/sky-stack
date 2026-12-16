extends Node3D
## Mountain casting, stage 1: one real mountain (Copernicus GLO-30, prepared
## offline by tools/mountain_test/prepare_dem.py), plain grey, low side sun.
##
## The terrain is a 20 x 20 km plane displaced in the shader from the stored
## 16-bit heights; nothing is generated here. Axes: x = east, -z = north,
## y = up, the summit at the origin (x, z).
##
## frame_view(bearing) puts the camera on the given compass bearing from the
## summit (0 = north of it, looking south), a little above the valley floor,
## and the sun low on the camera's right so one face is lit, the other dark.

@export var mountain := "weisshorn"
@export var bearing_deg := 0.0

var meta := {}
var grid := 0
var size_m := 20000.0
var height_m := 1.0
var heights := PackedFloat32Array()  # 0..1, row 0 = north
var summit := Vector3.ZERO
var sun_elevation := 14.0
var cam_dmin := 5500.0  # camera distance from the summit, metres
var cam_dmax := 9500.0
var cam_lift := 150.0  # camera height above the ground under it
var sun_side := 90.0  # degrees between the view and the sun (90 = from the right)

var terrain: MeshInstance3D
var cam: Camera3D
var sun: DirectionalLight3D
var world_env: WorldEnvironment


func _ready() -> void:
	_build_env()
	load_mountain(mountain)
	frame_view(bearing_deg)


func _build_env() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.74, 0.78, 0.84)
	sm.sky_horizon_color = Color(0.8, 0.81, 0.83)
	sm.ground_horizon_color = Color(0.45, 0.45, 0.46)
	sm.ground_bottom_color = Color(0.2, 0.2, 0.2)
	sm.sun_angle_max = 0.0
	sky.sky_material = sm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.32
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world_env = WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)
	sun = DirectionalLight3D.new()
	sun.light_energy = 1.0
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 32000.0
	sun.directional_shadow_split_1 = 0.08
	sun.directional_shadow_split_2 = 0.22
	sun.directional_shadow_split_3 = 0.5
	sun.directional_shadow_blend_splits = true
	sun.shadow_bias = 0.05
	sun.shadow_normal_bias = 1.5
	add_child(sun)
	RenderingServer.directional_shadow_atlas_set_size(8192, true)
	cam = Camera3D.new()
	cam.near = 5.0
	cam.far = 60000.0
	add_child(cam)
	cam.current = true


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
	var img := Image.create_from_data(grid, grid, false, Image.FORMAT_RF, heights.to_byte_array())
	var mat := ShaderMaterial.new()
	mat.shader = load("res://proto/mountain_test/mountain_grey.gdshader")
	mat.set_shader_parameter("hmap", ImageTexture.create_from_image(img))
	mat.set_shader_parameter("height_m", height_m)
	mat.set_shader_parameter("size_m", size_m)
	var pm := PlaneMesh.new()
	pm.size = Vector2(size_m, size_m)
	pm.subdivide_width = grid - 2
	pm.subdivide_depth = grid - 2
	if terrain == null:
		terrain = MeshInstance3D.new()
		add_child(terrain)
	terrain.mesh = pm
	terrain.material_override = mat
	terrain.custom_aabb = AABB(Vector3(-size_m / 2, 0, -size_m / 2), Vector3(size_m, height_m, size_m))
	summit = Vector3(0, height_at(0, 0), 0)


## Bilinear terrain height (metres) at world x, z.
func height_at(x: float, z: float) -> float:
	var fx := clampf((x / size_m + 0.5) * (grid - 1), 0, grid - 1.001)
	var fz := clampf((z / size_m + 0.5) * (grid - 1), 0, grid - 1.001)
	var ix := int(fx)
	var iz := int(fz)
	var tx := fx - ix
	var tz := fz - iz
	var a := lerpf(heights[iz * grid + ix], heights[iz * grid + ix + 1], tx)
	var b := lerpf(heights[(iz + 1) * grid + ix], heights[(iz + 1) * grid + ix + 1], tx)
	return lerpf(a, b, tz) * height_m


## Highest elevation angle (radians) of the terrain seen from `eye` along
## the horizontal direction `dir`, between distances d0 and d1.
func _ridge_angle(eye: Vector3, dir: Vector3, d0: float, d1: float) -> float:
	var best := -PI / 2
	var n := 80
	for i in n + 1:
		var d := lerpf(d0, d1, float(i) / n)
		var h := height_at(eye.x + dir.x * d, eye.z + dir.z * d)
		best = maxf(best, atan2(h - eye.y, d))
	return best


## Camera on compass bearing `bearing` (degrees, 0 = north of the summit),
## a little above the valley, picked among cam_dmin..cam_dmax so the nearer ridges
## hide as little of the mountain as possible; sun low on the camera's right.
func frame_view(bearing: float) -> void:
	bearing_deg = bearing
	var best := -INF
	var eye := Vector3.ZERO
	var look := Vector3.FORWARD
	var dist := 0.0
	var a_s := 0.0
	var a_b := 0.0
	# a fan of +-20 degrees around the bearing, cam_dmin..cam_dmax out
	for k in range(-4, 5):
		var b := deg_to_rad(bearing + k * 5.0)
		var out := Vector3(sin(b), 0, -cos(b))  # from summit towards the camera
		var d := cam_dmin
		while d <= cam_dmax:
			var g := height_at(out.x * d, out.z * d)
			var e := Vector3(out.x * d, g + cam_lift, out.z * d)
			var s_ang := atan2(summit.y - e.y, d)
			# the mountain shows above whatever stands in the near half
			var fg := maxf(_ridge_angle(e, -out, 150.0, d * 0.6), 0.0)
			var span := rad_to_deg(s_ang - fg)
			var score := span - 0.004 * e.y - 0.0004 * absf(d - (cam_dmin + cam_dmax) * 0.5 - 500.0) - 0.05 * absf(k * 5.0)
			if score > best:
				best = score
				eye = e
				look = -out
				dist = d
				a_s = s_ang
				a_b = fg
			d += 250.0
	# summit at ~75 % of the frame height, the mountain's foot at ~25 %
	var fov := clampf(rad_to_deg(2.0 * (a_s - a_b)), 18.0, 65.0)
	cam.fov = fov
	var pitch := a_s - deg_to_rad(fov) * 0.25
	cam.position = eye
	var target := eye + Vector3(look.x, tan(pitch), look.z) * 1000.0
	cam.look_at(target, Vector3.UP)
	# sun: sun_side degrees to the right of the view, sun_elevation degrees up
	var right := look.cross(Vector3.UP).normalized()
	var el := deg_to_rad(sun_elevation)
	var az := deg_to_rad(sun_side)
	var flat_dir := (right * sin(az) - look * cos(az)).normalized()
	var to_sun := (flat_dir * cos(el) + Vector3.UP * sin(el)).normalized()
	sun.look_at_from_position(Vector3.ZERO, -to_sun, Vector3.UP)
