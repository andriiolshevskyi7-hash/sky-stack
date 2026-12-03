class_name FlightTuning
extends RefCounted
## Flight feel, chase camera, joystick and plane look numbers, read once
## from res://config/flight_tuning.cfg (comments there explain every value).
## Missing file or keys fall back to the defaults below.

const PATH := "res://config/flight_tuning.cfg"

# [stick]
static var dead_zone := 0.06
static var curve := 1.5
# [steer]
static var bank_max_deg := 85.0
static var turn_rate_deg := 20.0
static var turn_shape := 1.6
static var climb_deg := 35.0
static var dive_deg := 65.0
static var pitch_rate_deg := 45.0
static var pitch_accel_deg := 120.0
static var path_gain := 2.6
static var release_gain := 0.9
static var release_rate_deg := 8.0
static var sag_deg := 8.0
# [roll]
static var roll_rate_deg := 180.0
static var roll_accel_deg := 300.0
static var roll_gain := 2.4
static var level_rate_deg := 45.0
static var level_gain := 1.3
# [pitch]
static var g_response := 0.8
static var turn_bleed := 1.3
# [camera]
static var screen_fraction := 0.25
static var plane_screen_y := 0.73
static var follow := 9.0
static var up_follow := 6.0
static var roll_follow := 0.0
static var roll_max_deg := 0.0
static var view_down_deg := 90.0
static var view_up_deg := 90.0
static var ground_clearance := 14.0
# [controls]
static var stick_size := 0.25
static var stick_follow := true
# [plane_look]
static var plane_ambient := 1.25
static var plane_sun := 1.15
static var plane_rim := 0.12
static var outline_light := 0.45

static var _loaded := false


static func load_file() -> void:
	if _loaded:
		return
	_loaded = true
	var cf := ConfigFile.new()
	if cf.load(PATH) != OK:
		push_warning("FlightTuning: %s not found, defaults used" % PATH)
		return
	dead_zone = cf.get_value("stick", "dead_zone", dead_zone)
	curve = cf.get_value("stick", "curve", curve)
	bank_max_deg = cf.get_value("steer", "bank_max_deg", bank_max_deg)
	turn_rate_deg = cf.get_value("steer", "turn_rate_deg", turn_rate_deg)
	turn_shape = cf.get_value("steer", "turn_shape", turn_shape)
	climb_deg = cf.get_value("steer", "climb_deg", climb_deg)
	dive_deg = cf.get_value("steer", "dive_deg", dive_deg)
	pitch_rate_deg = cf.get_value("steer", "pitch_rate_deg", pitch_rate_deg)
	pitch_accel_deg = cf.get_value("steer", "pitch_accel_deg", pitch_accel_deg)
	path_gain = cf.get_value("steer", "path_gain", path_gain)
	release_gain = cf.get_value("steer", "release_gain", release_gain)
	release_rate_deg = cf.get_value("steer", "release_rate_deg", release_rate_deg)
	sag_deg = cf.get_value("steer", "sag_deg", sag_deg)
	roll_rate_deg = cf.get_value("roll", "roll_rate_deg", roll_rate_deg)
	roll_accel_deg = cf.get_value("roll", "roll_accel_deg", roll_accel_deg)
	roll_gain = cf.get_value("roll", "roll_gain", roll_gain)
	level_rate_deg = cf.get_value("roll", "level_rate_deg", level_rate_deg)
	level_gain = cf.get_value("roll", "level_gain", level_gain)
	g_response = cf.get_value("pitch", "g_response", g_response)
	turn_bleed = cf.get_value("pitch", "turn_bleed", turn_bleed)
	screen_fraction = cf.get_value("camera", "screen_fraction", screen_fraction)
	plane_screen_y = cf.get_value("camera", "plane_screen_y", plane_screen_y)
	follow = cf.get_value("camera", "follow", follow)
	up_follow = cf.get_value("camera", "up_follow", up_follow)
	roll_follow = cf.get_value("camera", "roll_follow", roll_follow)
	roll_max_deg = cf.get_value("camera", "roll_max_deg", roll_max_deg)
	view_down_deg = cf.get_value("camera", "view_down_deg", view_down_deg)
	view_up_deg = cf.get_value("camera", "view_up_deg", view_up_deg)
	ground_clearance = cf.get_value("camera", "ground_clearance", ground_clearance)
	stick_size = cf.get_value("controls", "stick_size", stick_size)
	stick_follow = cf.get_value("controls", "stick_follow", stick_follow)
	plane_ambient = cf.get_value("plane_look", "ambient", plane_ambient)
	plane_sun = cf.get_value("plane_look", "sun", plane_sun)
	plane_rim = cf.get_value("plane_look", "rim", plane_rim)
	outline_light = cf.get_value("plane_look", "outline_light", outline_light)


## The plane-look numbers go to the voxel plane shaders.
static func apply_globals() -> void:
	load_file()
	RenderingServer.global_shader_parameter_set("plane_ambient", plane_ambient)
	RenderingServer.global_shader_parameter_set("plane_sun", plane_sun)
	RenderingServer.global_shader_parameter_set("plane_rim", plane_rim)
	RenderingServer.global_shader_parameter_set("plane_outline", outline_light)


## Stick axis with the dead zone and the response curve: small moves soft,
## full deflection full.
static func axis(a: float) -> float:
	load_file()
	var m := absf(a)
	if m < dead_zone:
		return 0.0
	return signf(a) * pow(minf(1.0, (m - dead_zone) / (1.0 - dead_zone)), curve)
