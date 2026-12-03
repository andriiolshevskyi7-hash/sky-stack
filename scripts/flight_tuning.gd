class_name FlightTuning
extends RefCounted
## Flight feel, chase camera, joystick and plane look numbers. Shipped
## values: res://config/flight_tuning.cfg (= «стандартні»); the player's own
## set («Застосувати для всієї гри»): user://flight_tuning.cfg, read over
## it. PARAMS lists every number (section, key, var, default, min, max,
## step, Ukrainian label): the free-flight Physics panel edits them live.

const PATH := "res://config/flight_tuning.cfg"
const USER_PATH := "user://flight_tuning.cfg"
const PRESET_PATH := "user://flight_preset.cfg"
const INTS := ["auto_level", "steer_mode"]

const PARAMS := [
	["mode", "steer_mode", "steer_mode", 1, 0.0, 1.0, 1.0, "Режим керування: 0 = класичний, 1 = як у War Thunder (напрямок джойстика = куди «голова» літака і тягне)"],
	["stick", "dead_zone", "dead_zone", 0.06, 0.0, 0.3, 0.01, "Мертва зона джойстика (частка відхилення): дрібне тремтіння пальця ігнорується"],
	["stick", "curve", "curve", 1.5, 0.5, 3.0, 0.05, "Крива чутливості джойстика: 1 = лінійно, більше = малі рухи м'якші"],
	["steer", "bank_max_deg", "bank_max_deg", 85.0, 30.0, 90.0, 1.0, "Класичний: повне відхилення вбік = цей нахил (градуси)"],
	["steer", "turn_rate_deg", "turn_rate_deg", 20.0, 5.0, 45.0, 0.5, "Класичний: поворот на повному нахилі (градуси/с), висота тримається сама"],
	["steer", "turn_shape", "turn_shape", 1.6, 0.5, 3.0, 0.05, "Класичний: як поворот залежить від нахилу (більше = малий нахил повертає ледь-ледь)"],
	["steer", "climb_deg", "climb_deg", 22.0, 5.0, 60.0, 1.0, "Класичний: повне вгору = кут набору (градуси)"],
	["steer", "dive_deg", "dive_deg", 65.0, 10.0, 85.0, 1.0, "Класичний: повне вниз = кут піке (градуси)"],
	["steer", "pitch_rate_deg", "pitch_rate_deg", 26.0, 5.0, 90.0, 1.0, "Класичний: найбільша швидкість руху носа вгору-вниз (градуси/с)"],
	["steer", "pitch_accel_deg", "pitch_accel_deg", 160.0, 20.0, 600.0, 5.0, "Інерція носа вгору-вниз (градуси/с²): менше = ніс рушає й зупиняється плавніше"],
	["steer", "path_gain", "path_gain", 3.2, 0.5, 8.0, 0.1, "Класичний: як твердо ніс виходить на потрібний кут"],
	["steer", "release_gain", "release_gain", 0.9, 0.2, 4.0, 0.05, "Після відпускання: як швидко набір/зниження згасає"],
	["steer", "release_rate_deg", "release_rate_deg", 8.0, 2.0, 40.0, 0.5, "Після відпускання: найбільша швидкість повернення носа до горизонту (градуси/с)"],
	["steer", "sag_deg", "sag_deg", 8.0, 0.0, 20.0, 0.5, "Відпустив у великому нахилі: на скільки градусів опускається ніс"],
	["wt", "bank_side_deg", "wt_bank_side_deg", 88.0, 45.0, 90.0, 1.0, "WT: джойстик рівно вбік = такий нахил (градуси)"],
	["wt", "bank_low_deg", "wt_bank_low_deg", 135.0, 95.0, 175.0, 1.0, "WT: джойстик вниз-вбік (діагональ) = такий нахил, напівдогори животом (градуси)"],
	["wt", "pull_rate_deg", "wt_pull_rate_deg", 24.0, 8.0, 60.0, 0.5, "WT: сила тяги на повному відхиленні = швидкість повороту носа (градуси/с); вгору = петля"],
	["wt", "turn_gain", "wt_turn_gain", 1.0, 0.3, 2.0, 0.05, "WT: підсилення повороту вбік (множник тяги, коли тягне вбік)"],
	["wt", "push_rate_deg", "wt_push_rate_deg", 20.0, 5.0, 60.0, 0.5, "WT: джойстик униз = ніс униз з такою швидкістю (градуси/с), без перевертання"],
	["wt", "dive_max_deg", "wt_dive_max_deg", 70.0, 30.0, 85.0, 1.0, "WT: найкрутіше піке від джойстика вниз і вниз-вбік (градуси); вниз-вбік стає спіраллю зі зниженням"],
	["wt", "align_deg", "wt_align_deg", 50.0, 10.0, 120.0, 1.0, "WT: літак починає тягнути, коли нахил ближче за стільки градусів до потрібного"],
	["wt", "level_rate_deg", "wt_level_rate_deg", 75.0, 20.0, 200.0, 1.0, "WT: відпустив — найбільша швидкість вирівнювання крил (градуси/с)"],
	["wt", "level_gain", "wt_level_gain", 2.0, 0.5, 5.0, 0.05, "WT: відпустив — як м'яко крила підходять до горизонту"],
	["wt", "release_rate_deg", "wt_release_rate_deg", 14.0, 2.0, 40.0, 0.5, "WT: відпустив — найбільша швидкість повернення носа до горизонту (градуси/с)"],
	["roll", "roll_rate_deg", "roll_rate_deg", 180.0, 30.0, 400.0, 5.0, "Найбільша швидкість крену (градуси/с)"],
	["roll", "roll_accel_deg", "roll_accel_deg", 300.0, 50.0, 1500.0, 10.0, "Інерція крену (градуси/с²): менше = нахил набирається й гаситься м'якше"],
	["roll", "roll_gain", "roll_gain", 2.4, 0.5, 8.0, 0.1, "Як швидко нахил підходить до потрібного й гаситься біля нього"],
	["roll", "roll_curve", "roll_curve", 1.0, 0.5, 3.0, 0.05, "Класичний: крива нахилу (більше = малий рух джойстика дає менший нахил)"],
	["roll", "auto_level", "auto_level", 1, 0.0, 1.0, 1.0, "Автовирівнювання: 1 = відпустив і літак вирівнюється, 0 = тримає положення"],
	["roll", "level_rate_deg", "level_rate_deg", 45.0, 10.0, 200.0, 1.0, "Класичний: відпустив — найбільша швидкість вирівнювання (градуси/с)"],
	["roll", "level_gain", "level_gain", 1.7, 0.3, 5.0, 0.05, "Класичний: відпустив — як м'яко крила підходять до горизонту"],
	["pitch", "g_mult", "g_mult", 1.0, 0.4, 2.0, 0.05, "Максимальне перевантаження (множник до межі літака)"],
	["pitch", "g_response", "g_response", 0.8, 0.2, 3.0, 0.05, "Як швидко стрілка перевантаження йде за маневром"],
	["pitch", "turn_bleed", "turn_bleed", 4.5, 0.0, 12.0, 0.1, "Втрата швидкості в поворотах (множник; більше = важчий)"],
	["pitch", "climb_bleed", "climb_bleed", 1.0, 0.0, 2.0, 0.05, "Втрата швидкості в наборі висоти (множник)"],
	["pitch", "dive_gain", "dive_gain", 1.0, 0.0, 2.0, 0.05, "Приріст швидкості в піке (множник)"],
	["weight", "mass", "mass", 1.0, 0.4, 3.0, 0.05, "Маса: більше = повільніше розганяється й гальмує"],
	["weight", "inertia", "inertia", 1.0, 0.4, 3.0, 0.05, "Інерція: більше = крен і ніс рушають і зупиняються важче"],
	["weight", "response", "response", 1.0, 0.3, 3.0, 0.05, "Швидкість реакції на джойстик (множник)"],
	["engine", "thrust", "thrust", 1.0, 0.4, 2.5, 0.05, "Тяга двигуна (множник): розгін"],
	["engine", "top_speed", "top_speed", 1.0, 0.6, 1.6, 0.02, "Максимальна швидкість (множник)"],
	["camera", "screen_fraction", "screen_fraction", 0.25, 0.1, 0.5, 0.01, "Розмах крил літака як частка ширини екрана"],
	["camera", "distance", "cam_distance", 1.0, 0.5, 2.5, 0.05, "Відстань камери (множник; більше = далі)"],
	["camera", "height_deg", "cam_height_deg", 0.0, -10.0, 30.0, 0.5, "Висота камери над літаком (градуси; камера дивиться трохи згори)"],
	["camera", "plane_screen_y", "plane_screen_y", 0.73, 0.5, 0.9, 0.01, "Де літак на екрані по висоті (частка згори)"],
	["camera", "follow", "follow", 9.0, 1.0, 30.0, 0.5, "Плавність камери: як швидко йде за носом (більше = тісніше)"],
	["camera", "up_follow", "up_follow", 6.0, 1.0, 20.0, 0.5, "Як швидко камера вирівнює свій «верх»"],
	["camera", "roll_follow", "roll_follow", 0.0, 0.0, 1.0, 0.05, "Нахил горизонту разом із літаком: 0 = завжди рівний, 1 = 100%"],
	["camera", "roll_max_deg", "roll_max_deg", 0.0, 0.0, 180.0, 1.0, "Найбільший нахил горизонту (градуси)"],
	["camera", "view_down_deg", "view_down_deg", 90.0, 0.0, 90.0, 1.0, "Обмеження в піке: наскільки камера дивиться вниз разом із носом (90 = повністю)"],
	["camera", "view_up_deg", "view_up_deg", 90.0, 0.0, 90.0, 1.0, "Обмеження в наборі: наскільки камера дивиться вгору разом із носом (90 = повністю)"],
	["camera", "ground_clearance", "ground_clearance", 14.0, 2.0, 60.0, 1.0, "Найменша висота камери над землею"],
	["controls", "stick_size", "stick_size", 0.25, 0.12, 0.45, 0.01, "Діаметр кола джойстика як частка висоти екрана"],
	["controls", "stick_full", "stick_full", 0.9, 0.3, 1.0, 0.05, "Повне відхилення на такій частці радіуса кола (0,9 = біля краю; відхилення завжди рахується від розміру кола, тож більше коло = точніше)"],
	["plane_look", "ambient", "plane_ambient", 1.25, 0.5, 2.0, 0.05, "Яскравість літака: розсіяне світло неба"],
	["plane_look", "sun", "plane_sun", 1.15, 0.5, 2.0, 0.05, "Сонце на моделі літака"],
	["plane_look", "rim", "plane_rim", 0.12, 0.0, 0.6, 0.01, "Світле підсвічування контуру"],
	["plane_look", "outline_light", "outline_light", 0.45, 0.0, 1.0, 0.05, "Обвідка літака: 0 = чорна, 1 = світла"],
]

# [mode]
static var steer_mode: int = 1
# [stick]
static var dead_zone: float = 0.06
static var curve: float = 1.5
# [steer]
static var bank_max_deg: float = 85.0
static var turn_rate_deg: float = 20.0
static var turn_shape: float = 1.6
static var climb_deg: float = 22.0
static var dive_deg: float = 65.0
static var pitch_rate_deg: float = 26.0
static var pitch_accel_deg: float = 160.0
static var path_gain: float = 3.2
static var release_gain: float = 0.9
static var release_rate_deg: float = 8.0
static var sag_deg: float = 8.0
# [wt]
static var wt_bank_side_deg: float = 88.0
static var wt_bank_low_deg: float = 135.0
static var wt_pull_rate_deg: float = 24.0
static var wt_turn_gain: float = 1.0
static var wt_push_rate_deg: float = 20.0
static var wt_dive_max_deg: float = 70.0
static var wt_align_deg: float = 50.0
static var wt_level_rate_deg: float = 75.0
static var wt_level_gain: float = 2.0
static var wt_release_rate_deg: float = 14.0
# [roll]
static var roll_rate_deg: float = 180.0
static var roll_accel_deg: float = 300.0
static var roll_gain: float = 2.4
static var roll_curve: float = 1.0
static var auto_level: int = 1
static var level_rate_deg: float = 45.0
static var level_gain: float = 1.7
# [pitch]
static var g_mult: float = 1.0
static var g_response: float = 0.8
static var turn_bleed: float = 4.5
static var climb_bleed: float = 1.0
static var dive_gain: float = 1.0
# [weight]
static var mass: float = 1.0
static var inertia: float = 1.0
static var response: float = 1.0
# [engine]
static var thrust: float = 1.0
static var top_speed: float = 1.0
# [camera]
static var screen_fraction: float = 0.25
static var cam_distance: float = 1.0
static var cam_height_deg: float = 0.0
static var plane_screen_y: float = 0.73
static var follow: float = 9.0
static var up_follow: float = 6.0
static var roll_follow: float = 0.0
static var roll_max_deg: float = 0.0
static var view_down_deg: float = 90.0
static var view_up_deg: float = 90.0
static var ground_clearance: float = 14.0
# [controls]
static var stick_size: float = 0.25
static var stick_full: float = 0.9
# [plane_look]
static var plane_ambient: float = 1.25
static var plane_sun: float = 1.15
static var plane_rim: float = 0.12
static var outline_light: float = 0.45

## The shipped values (res:// file), for «Скинути до стандартних».
static var defaults := {}
static var _loaded := false


static func load_file() -> void:
	if _loaded:
		return
	_loaded = true
	var cf := ConfigFile.new()
	if cf.load(PATH) == OK:
		_read(cf)
	else:
		push_warning("FlightTuning: %s not found, defaults used" % PATH)
	defaults = values()
	var uf := ConfigFile.new()
	if uf.load(USER_PATH) == OK:
		_read(uf)


static func _read(cf: ConfigFile) -> void:
	for p in PARAMS:
		if cf.has_section_key(p[0], p[1]):
			set_value(p[2], cf.get_value(p[0], p[1]))


## Every value by var name.
static func values() -> Dictionary:
	var d := {}
	for p in PARAMS:
		d[p[2]] = get_value(p[2])
	return d


static func set_values(d: Dictionary) -> void:
	for k in d:
		set_value(k, d[k])


## The row of PARAMS for a var name (empty = none).
static func param(var_name: String) -> Array:
	for p in PARAMS:
		if p[2] == var_name:
			return p
	return []


static func get_value(var_name: String) -> float:
	match var_name:
		"steer_mode":
			return float(steer_mode)
		"dead_zone":
			return dead_zone
		"curve":
			return curve
		"bank_max_deg":
			return bank_max_deg
		"turn_rate_deg":
			return turn_rate_deg
		"turn_shape":
			return turn_shape
		"climb_deg":
			return climb_deg
		"dive_deg":
			return dive_deg
		"pitch_rate_deg":
			return pitch_rate_deg
		"pitch_accel_deg":
			return pitch_accel_deg
		"path_gain":
			return path_gain
		"release_gain":
			return release_gain
		"release_rate_deg":
			return release_rate_deg
		"sag_deg":
			return sag_deg
		"wt_bank_side_deg":
			return wt_bank_side_deg
		"wt_bank_low_deg":
			return wt_bank_low_deg
		"wt_pull_rate_deg":
			return wt_pull_rate_deg
		"wt_turn_gain":
			return wt_turn_gain
		"wt_push_rate_deg":
			return wt_push_rate_deg
		"wt_dive_max_deg":
			return wt_dive_max_deg
		"wt_align_deg":
			return wt_align_deg
		"wt_level_rate_deg":
			return wt_level_rate_deg
		"wt_level_gain":
			return wt_level_gain
		"wt_release_rate_deg":
			return wt_release_rate_deg
		"roll_rate_deg":
			return roll_rate_deg
		"roll_accel_deg":
			return roll_accel_deg
		"roll_gain":
			return roll_gain
		"roll_curve":
			return roll_curve
		"auto_level":
			return float(auto_level)
		"level_rate_deg":
			return level_rate_deg
		"level_gain":
			return level_gain
		"g_mult":
			return g_mult
		"g_response":
			return g_response
		"turn_bleed":
			return turn_bleed
		"climb_bleed":
			return climb_bleed
		"dive_gain":
			return dive_gain
		"mass":
			return mass
		"inertia":
			return inertia
		"response":
			return response
		"thrust":
			return thrust
		"top_speed":
			return top_speed
		"screen_fraction":
			return screen_fraction
		"cam_distance":
			return cam_distance
		"cam_height_deg":
			return cam_height_deg
		"plane_screen_y":
			return plane_screen_y
		"follow":
			return follow
		"up_follow":
			return up_follow
		"roll_follow":
			return roll_follow
		"roll_max_deg":
			return roll_max_deg
		"view_down_deg":
			return view_down_deg
		"view_up_deg":
			return view_up_deg
		"ground_clearance":
			return ground_clearance
		"stick_size":
			return stick_size
		"stick_full":
			return stick_full
		"plane_ambient":
			return plane_ambient
		"plane_sun":
			return plane_sun
		"plane_rim":
			return plane_rim
		"outline_light":
			return outline_light
	return 0.0


static func set_value(var_name: String, v: Variant) -> void:
	var f := float(v) if (v is float or v is int or v is bool) else float(str(v))
	match var_name:
		"steer_mode":
			steer_mode = roundi(f)
		"dead_zone":
			dead_zone = f
		"curve":
			curve = f
		"bank_max_deg":
			bank_max_deg = f
		"turn_rate_deg":
			turn_rate_deg = f
		"turn_shape":
			turn_shape = f
		"climb_deg":
			climb_deg = f
		"dive_deg":
			dive_deg = f
		"pitch_rate_deg":
			pitch_rate_deg = f
		"pitch_accel_deg":
			pitch_accel_deg = f
		"path_gain":
			path_gain = f
		"release_gain":
			release_gain = f
		"release_rate_deg":
			release_rate_deg = f
		"sag_deg":
			sag_deg = f
		"wt_bank_side_deg":
			wt_bank_side_deg = f
		"wt_bank_low_deg":
			wt_bank_low_deg = f
		"wt_pull_rate_deg":
			wt_pull_rate_deg = f
		"wt_turn_gain":
			wt_turn_gain = f
		"wt_push_rate_deg":
			wt_push_rate_deg = f
		"wt_dive_max_deg":
			wt_dive_max_deg = f
		"wt_align_deg":
			wt_align_deg = f
		"wt_level_rate_deg":
			wt_level_rate_deg = f
		"wt_level_gain":
			wt_level_gain = f
		"wt_release_rate_deg":
			wt_release_rate_deg = f
		"roll_rate_deg":
			roll_rate_deg = f
		"roll_accel_deg":
			roll_accel_deg = f
		"roll_gain":
			roll_gain = f
		"roll_curve":
			roll_curve = f
		"auto_level":
			auto_level = roundi(f)
		"level_rate_deg":
			level_rate_deg = f
		"level_gain":
			level_gain = f
		"g_mult":
			g_mult = f
		"g_response":
			g_response = f
		"turn_bleed":
			turn_bleed = f
		"climb_bleed":
			climb_bleed = f
		"dive_gain":
			dive_gain = f
		"mass":
			mass = f
		"inertia":
			inertia = f
		"response":
			response = f
		"thrust":
			thrust = f
		"top_speed":
			top_speed = f
		"screen_fraction":
			screen_fraction = f
		"cam_distance":
			cam_distance = f
		"cam_height_deg":
			cam_height_deg = f
		"plane_screen_y":
			plane_screen_y = f
		"follow":
			follow = f
		"up_follow":
			up_follow = f
		"roll_follow":
			roll_follow = f
		"roll_max_deg":
			roll_max_deg = f
		"view_down_deg":
			view_down_deg = f
		"view_up_deg":
			view_up_deg = f
		"ground_clearance":
			ground_clearance = f
		"stick_size":
			stick_size = f
		"stick_full":
			stick_full = f
		"plane_ambient":
			plane_ambient = f
		"plane_sun":
			plane_sun = f
		"plane_rim":
			plane_rim = f
		"outline_light":
			outline_light = f


## The values as a config file text (sections, Ukrainian comments): what
## gets saved and copied for sending.
static func to_text() -> String:
	var s := "; Налаштування польоту, камери й джойстика (один файл для всієї гри).\n"
	s += "; Збережено з панелі «Фізика». Рядки з \";\" — коментарі.\n"
	var sec := ""
	for p in PARAMS:
		if p[0] != sec:
			sec = p[0]
			s += "\n[%s]\n" % sec
		s += "; %s\n" % p[7]
		var v := get_value(p[2])
		if INTS.has(p[2]):
			s += "%s = %d\n" % [p[1], roundi(v)]
		else:
			s += "%s = %s\n" % [p[1], _num(v)]
	return s


static func _num(v: float) -> String:
	var t := "%.3f" % v
	while t.ends_with("0") and not t.ends_with(".0"):
		t = t.left(t.length() - 1)
	return t


static func save_to(path: String) -> bool:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(to_text())
	f.close()
	return true


## Read a saved file (a preset) into the live values; false = none.
static func load_from(path: String) -> bool:
	var cf := ConfigFile.new()
	if cf.load(path) != OK:
		return false
	_read(cf)
	return true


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


static func wt_mode() -> bool:
	return steer_mode == 1
