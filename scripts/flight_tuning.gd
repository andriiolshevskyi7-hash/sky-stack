class_name FlightTuning
extends RefCounted
## Flight feel, chase camera and plane look numbers, read once from
## res://config/flight_tuning.cfg (comments there explain every value).
## Missing file or keys fall back to the defaults below.

const PATH := "res://config/flight_tuning.cfg"

# [stick]
static var dead_zone := 0.08
static var curve := 2.2
# [roll]
static var bank_max_deg := 70.0
static var flip_stick := 0.96
static var roll_rate_deg := 105.0
static var roll_accel_deg := 240.0
static var bank_gain := 2.2
static var auto_level := 1.1
# [pitch]
static var nose_level := 0.9
static var g_response := 0.8
static var turn_bleed := 1.3
# [camera]
static var screen_fraction := 0.33
static var height_deg := 12.0
static var look_ahead := 0.6
static var tilt_deg := 6.0
static var follow := 6.0
static var up_follow := 4.0
static var roll_follow := 0.18
static var roll_max_deg := 22.0
static var ground_clearance := 14.0
# [plane_look]
static var plane_ambient := 1.5
static var plane_sun := 1.15
static var plane_rim := 0.25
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
	bank_max_deg = cf.get_value("roll", "bank_max_deg", bank_max_deg)
	flip_stick = cf.get_value("roll", "flip_stick", flip_stick)
	roll_rate_deg = cf.get_value("roll", "roll_rate_deg", roll_rate_deg)
	roll_accel_deg = cf.get_value("roll", "roll_accel_deg", roll_accel_deg)
	bank_gain = cf.get_value("roll", "bank_gain", bank_gain)
	auto_level = cf.get_value("roll", "auto_level", auto_level)
	nose_level = cf.get_value("pitch", "nose_level", nose_level)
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
