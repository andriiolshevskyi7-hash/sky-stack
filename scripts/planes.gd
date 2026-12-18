class_name Planes
## The planes, their stats and upgrades: the little red touring plane (the
## player's for now) and the fighter made in Sculta (the bots'). "model" is
## the PlaneModel kind (default "tourer"); branch (light / heavy / attack)
## decides the flight model and cockpit.

enum { LIGHT, HEAVY, ATTACK }
const BRANCH_NAMES := ["LIGHT FIGHTERS", "HEAVY FIGHTERS", "ATTACKERS"]
const UPGRADES := ["engine", "armor", "guns", "missiles", "flares"]
const UPGRADE_NAMES := ["ENGINE", "ARMOR", "GUNS", "MISSILES", "FLARES"]
const MAX_LEVEL := 5

const LIST := [
	{"id": "tourer", "name": "TOURER", "code": "T-1", "branch": LIGHT, "tier": 2, "price": 0, "rank": 0,
		"speed": 1.02, "turn": 1.18, "hp": 0.9, "gun": 0.95, "missiles": 4, "flares": 3, "ceiling": 1600.0},
	{"id": "fighter", "name": "FIGHTER", "code": "F-1", "branch": LIGHT, "tier": 2, "price": 0, "rank": 0, "model": "fighter",
		"speed": 1.02, "turn": 1.18, "hp": 0.9, "gun": 0.95, "missiles": 4, "flares": 3, "ceiling": 2000.0},
]


static func index_of(id: String) -> int:
	for i in LIST.size():
		if LIST[i]["id"] == id:
			return i
	return 0


static func upgrade_cost(plane: int, level: int) -> int:
	# cost of going from `level` to level + 1
	return int((120 + 90 * level) * (1.0 + 0.6 * (int(LIST[plane]["tier"]) - 1)))


## Final stats (dictionary used by Jet) for a plane at given upgrade levels.
## base: the settings dictionary (speed, turn ...).
static func stats(plane: int, lv: Dictionary) -> Dictionary:
	var p: Dictionary = LIST[plane]
	return {
		"speed_mult": float(p["speed"]) * (1.0 + 0.03 * int(lv.get("engine", 0))),
		"turn_mult": float(p["turn"]) * (1.0 + 0.015 * int(lv.get("engine", 0))),
		"hp": 100.0 * float(p["hp"]) * (1.0 + 0.08 * int(lv.get("armor", 0))),
		"gun": float(p["gun"]) * (1.0 + 0.07 * int(lv.get("guns", 0))),
		"missiles": int(p["missiles"]) + (int(lv.get("missiles", 0)) + 1) / 2,
		"lock_time": 0.8 * (1.0 - 0.06 * int(lv.get("missiles", 0))),
		"flares": int(p["flares"]) + int(lv.get("flares", 0)),
		# (a propeller plane only just over the mountains: the first one
		# under the high ranges, each engine level 100 m more)
		"ceiling": float(p.get("ceiling", 2000.0)) + 100.0 * int(lv.get("engine", 0)),
	}


## Flight-model class traits (light / heavy / attack):
##  vs     stall speed at 1 G (m/s)          vmil  top level speed, military
##  vab    top level speed, afterburner      tw    thrust/weight at military
##  max_g  structural / pilot G limit         roll  max roll rate (rad/s)
##  ind    induced-drag factor (k * CLmax): how much speed a hard turn bleeds
##  agile  control response (1/s): how fast roll / G build up (inertia)
const CLASS_PHYS := [
	{"vs": 46.0, "vmil": 150.0, "vab": 198.0, "tw": 0.62, "max_g": 9.0, "roll": 4.4, "ind": 0.10, "agile": 6.0},
	{"vs": 56.0, "vmil": 172.0, "vab": 238.0, "tw": 0.58, "max_g": 7.5, "roll": 2.9, "ind": 0.13, "agile": 3.8},
	{"vs": 42.0, "vmil": 136.0, "vab": 168.0, "tw": 0.50, "max_g": 6.5, "roll": 2.3, "ind": 0.11, "agile": 3.0},
]


## Physical flight parameters for a plane at given upgrade levels. Speed /
## turn multipliers of the plane and the engine upgrade shape them; speeds
## are scaled by `speed_scale` (debug tuning, 1 = as designed).
static func physics(plane: int, lv: Dictionary, speed_scale: float = 1.0) -> Dictionary:
	var p: Dictionary = LIST[plane]
	var c: Dictionary = CLASS_PHYS[int(p["branch"])]
	var eng := int(lv.get("engine", 0))
	var sm: float = float(p["speed"]) / float([0.95, 1.04, 0.88][int(p["branch"])]) # relative to tier 1 of the class
	var tm: float = float(p["turn"]) / float([1.12, 0.98, 1.0][int(p["branch"])])
	return {
		"vs": c["vs"] / sqrt(tm) * speed_scale,
		"vmil": c["vmil"] * sm * (1.0 + 0.02 * eng) * speed_scale,
		"vab": c["vab"] * sm * (1.0 + 0.025 * eng) * speed_scale,
		"tw": c["tw"] * (1.0 + 0.04 * eng),
		"max_g": c["max_g"] * (0.94 + 0.06 * tm),
		"roll": c["roll"] * tm,
		"ind": c["ind"],
		"agile": c["agile"] * tm,
	}


## 0..1 bars for the hangar.
static func bars(plane: int, lv: Dictionary) -> Array:
	var st := stats(plane, lv)
	return [
		clampf((st["speed_mult"] - 0.8) / 0.6, 0.0, 1.0),
		clampf((st["turn_mult"] - 0.9) / 0.55, 0.0, 1.0),
		clampf((st["hp"] - 70.0) / 170.0, 0.0, 1.0),
		clampf((st["gun"] * 0.6 + st["missiles"] / 12.0 - 0.6) / 1.0, 0.0, 1.0),
	]
