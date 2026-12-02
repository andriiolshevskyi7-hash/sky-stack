class_name FlightTuning
extends RefCounted
## Flight feel, chase camera and plane look numbers, read once from
## res://config/flight_tuning.cfg (comments there explain every value).
## Missing file or keys fall back to the defaults below.

const PATH := "res://config/flight_tuning.cfg"

# [stick]
static var dead_zone := 0.08
static var curve := 2.2
# [steer] (the stick is a direction on the screen)
static var turn_rate_deg := 26.0
static var bank_max_deg := 75.0
static var climb_deg := 30.0
static var dive_deg := 45.0
static var pitch_rate_deg := 22.0
static var path_gain := 1.6
static var turn_assist := 1.8
static var push_g := -0.3
static var dive_assist_g := 2.5
static var dive_rate_deg := 22.0
static var slice_bank_deg := 75.0
# [roll]
static var roll_rate_deg := 110.0
static var roll_accel_deg := 300.0
static var roll_gain := 3.0
# [pitch]
static var g_response := 0.8
static var turn_bleed := 1.3
# [camera]
static var screen_fraction := 0.33
static var height_deg := 12.0
static var look_ahead := 0.6
static var tilt_deg := 6.0
static var view_down_deg := 22.0
static var view_up_deg := 40.0
static var follow := 6.0
static var up_follow := 4.0
static var roll_follow := 0.18
static var roll_max_deg := 22.0
static var ground_clearance := 14.0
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
	turn_rate_deg = cf.get_value("steer", "turn_rate_deg", turn_rate_deg)
	bank_max_deg = cf.get_value("steer", "bank_max_deg", bank_max_deg)
	climb_deg = cf.get_value("steer", "climb_deg", climb_deg)
	dive_deg = cf.get_value("steer", "dive_deg", dive_deg)
	pitch_rate_deg = cf.get_value("steer", "pitch_rate_deg", pitch_rate_deg)
	path_gain = cf.get_value("steer", "path_gain", path_gain)
	turn_assist = cf.get_value("steer", "turn_assist", turn_assist)
	push_g = cf.get_value("steer", "push_g", push_g)
	dive_assist_g = cf.get_value("steer", "dive_assist_g", dive_assist_g)
	dive_rate_deg = cf.get_value("steer", "dive_rate_deg", dive_rate_deg)
	slice_bank_deg = cf.get_value("steer", "slice_bank_deg", slice_bank_deg)
	roll_rate_deg = cf.get_value("roll", "roll_rate_deg", roll_rate_deg)
	roll_accel_deg = cf.get_value("roll", "roll_accel_deg", roll_accel_deg)
	roll_gain = cf.get_value("roll", "roll_gain", roll_gain)
	g_response = cf.get_value("pitch", "g_response", g_response)
	turn_bleed = cf.get_value("pitch", "turn_bleed", turn_bleed)
	screen_fraction = cf.get_value("camera", "screen_fraction", screen_fraction)
	height_deg = cf.get_value("camera", "height_deg", height_deg)
	look_ahead = cf.get_value("camera", "look_ahead", look_ahead)
	tilt_deg = cf.get_value("camera", "tilt_deg", tilt_deg)
	follow = cf.get_value("camera", "follow", follow)
	up_follow = cf.get_value("camera", "up_follow", up_follow)
	roll_follow = cf.get_value("camera", "roll_follow", roll_follow)
	roll_max_deg = cf.get_value("camera", "roll_max_deg", roll_max_deg)
	ground_clearance = cf.get_value("camera", "ground_clearance", ground_clearance)
	view_down_deg = cf.get_value("camera", "view_down_deg", view_down_deg)
	view_up_deg = cf.get_value("camera", "view_up_deg", view_up_deg)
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
