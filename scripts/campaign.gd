class_name Campaign
extends RefCounted
## The story campaign «Вальдмарк. Пілот» as data: res://campaign/campaign.json
## lists the acts and their missions in order, res://campaign/missions/<id>.json
## describes one mission (map, time of day, weather, the player's plane,
## allies, phases with spawns and objectives, bonus objectives, special
## ratings). Adding a mission = adding a JSON file and its id to an act.
## Every text in the data is a key of locale/strings.csv.
##
## Progress lives in Profile.data["campaign"]: {"done": {id: true},
## "best": {id: rating}}. A mission is open when it is the first one or the
## one before it is done.
##
## Mission file:
##   id, num, day, title, plane (fighter | attacker | bomber), plane_label
##   (optional text instead of the plane's name), missiles (rockets |
##   homing), map (Maps id it is flown on now), map_wanted (the map it is
##   written for, see C_MAP_*), time (day | night), weather, ground (war |
##   none: the valley's ground war), par_time (s, for the rating), fuel,
##   allies [{name, skill}], rating {min | fixed | none | no_accuracy},
##   temp_note,
##   phases [{id, spawn [{team, count, skill, role, tag, name, at}],
##     objectives [...], time_limit}], bonus [...]
## Objectives: kill {count, tag}, destroy {targets {team, group, kinds},
##   count}, protect {targets, max_lost}, reach {at [x, z], radius},
##   survive {seconds}; bonus also hull_above {value}, time_under {seconds}.
##   Any objective may carry mark [x, z] for the briefing map.

const DIR := "res://campaign"
const PLANE_IDS := {"fighter": "vireo", "attacker": "halberd", "bomber": "halberd"}
const PLANE_LABELS := {"fighter": "C_PLANE_FIGHTER", "attacker": "C_PLANE_ATTACKER", "bomber": "C_PLANE_BOMBER"}
const OBJ_TYPES := ["kill", "destroy", "protect", "reach", "survive"]
const BONUS_TYPES := ["kill", "destroy", "reach", "hull_above", "time_under"]
const ROLES := {"dogfighter": BotBrain.DOGFIGHTER, "interceptor": BotBrain.INTERCEPTOR, "attacker": BotBrain.ATTACKER, "escort": BotBrain.ESCORT}

static var _data := {}
static var _missions := {}


static func _load_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		push_error("Campaign: missing %s" % path)
		return null
	var v = JSON.parse_string(FileAccess.get_file_as_string(path))
	if v == null:
		push_error("Campaign: bad JSON in %s" % path)
	return v


static func data() -> Dictionary:
	if _data.is_empty():
		var d = _load_json(DIR + "/campaign.json")
		_data = d if d is Dictionary else {"acts": []}
	return _data


static func acts() -> Array:
	return data().get("acts", [])


## Every mission id in story order.
static func mission_ids() -> Array:
	var out: Array = []
	for a: Dictionary in acts():
		out.append_array(a["missions"])
	return out


static func mission(id: String) -> Dictionary:
	if not _missions.has(id):
		var d = _load_json("%s/missions/%s.json" % [DIR, id])
		_missions[id] = d if d is Dictionary else {}
	return _missions[id]


## Index of the act holding a mission (-1 if none).
static func act_of(id: String) -> int:
	var a := acts()
	for i in a.size():
		if id in a[i]["missions"]:
			return i
	return -1


static func next_id(id: String) -> String:
	var ids := mission_ids()
	var i := ids.find(id)
	return ids[i + 1] if i >= 0 and i + 1 < ids.size() else ""


# ------------------------------------------------------------------ progress

static func _prog() -> Dictionary:
	if not Profile.data.has("campaign") or not Profile.data["campaign"] is Dictionary:
		Profile.data["campaign"] = {"done": {}, "best": {}}
	var c: Dictionary = Profile.data["campaign"]
	if not c.has("done"):
		c["done"] = {}
	if not c.has("best"):
		c["best"] = {}
	return c


static func is_done(id: String) -> bool:
	return _prog()["done"].get(id, false)


static func best(id: String) -> int:
	return int(_prog()["best"].get(id, 0))


static func is_unlocked(id: String) -> bool:
	var ids := mission_ids()
	var i := ids.find(id)
	return i == 0 or (i > 0 and is_done(ids[i - 1]))


static func act_unlocked(i: int) -> bool:
	var a := acts()
	return i >= 0 and i < a.size() and not a[i]["missions"].is_empty() and is_unlocked(a[i]["missions"][0])


## Any mission flown to the end (the menu says CONTINUE then).
static func has_progress() -> bool:
	return not (_prog()["done"] as Dictionary).is_empty()


## The first open mission not done yet (the "continue" target).
static func current_id() -> String:
	for id: String in mission_ids():
		if not is_done(id):
			return id
	var ids := mission_ids()
	return ids[ids.size() - 1] if not ids.is_empty() else ""


## Mark a mission done with a rating (0 = no rating); true on a new best.
static func record(id: String, rating: int) -> bool:
	var p := _prog()
	p["done"][id] = true
	var nb := rating > int(p["best"].get(id, 0))
	if nb:
		p["best"][id] = rating
	Profile.save()
	return nb


# ------------------------------------------------------------------ helpers

## (every mission flies on the main map now, Maps.MAIN; its own "map" is
## the small map it was laid out for, still checked to be a real one)
static func map_index(_m: Dictionary) -> int:
	return Maps.index_of(Maps.MAIN)


static func _map_known(id: String) -> bool:
	for d: Dictionary in Maps.LIST:
		if d["id"] == id:
			return true
	return false


static func plane_index(m: Dictionary) -> int:
	var pid: String = PLANE_IDS.get(m.get("plane", "fighter"), "vireo")
	for i in Planes.LIST.size():
		if Planes.LIST[i]["id"] == pid:
			return i
	return 0


static func plane_label(m: Dictionary) -> String:
	return m.get("plane_label", PLANE_LABELS.get(m.get("plane", "fighter"), "C_PLANE_FIGHTER"))


static func fmt_time(sec: float) -> String:
	var t := maxi(0, int(ceil(sec)))
	return "%d:%02d" % [t / 60, t % 60]


## Display text of an objective: its key, with its numbers filled in.
static func objective_text(o: Dictionary) -> String:
	var t := TranslationServer.translate(o.get("text", ""))
	match o.get("type", ""):
		"survive":
			return "%s %s" % [t, fmt_time(float(o.get("seconds", 0)))]
		"hull_above":
			return t % int(round(float(o.get("value", 0.5)) * 100.0))
		"time_under":
			return t % fmt_time(float(o.get("seconds", 0)))
	return t


# ------------------------------------------------------------------ rating

## Дід's rating 1..10 from the mission stats: {time, par, hull (0..1 left),
## shots, hits, bonus_done, bonus_total}. Returns {rating, parts {time,
## hull, acc, bonus} each 0..1 or -1 when it does not count}. Story
## overrides: rating.fixed, rating.min; rating.none -> rating 0.
static func rate(m: Dictionary, st: Dictionary) -> Dictionary:
	var parts := {}
	var par := maxf(60.0, float(st.get("par", m.get("par_time", 540))))
	parts["time"] = clampf(1.0 - (float(st.get("time", 0.0)) - par) / par, 0.0, 1.0)
	parts["hull"] = clampf(float(st.get("hull", 1.0)), 0.0, 1.0)
	var shots := int(st.get("shots", 0))
	# accuracy counts in every combat mission (holding fire and letting the
	# wingmen do the work scores 0); only a mission marked no_accuracy (the
	# training patrol) leaves it out
	var rd0: Dictionary = m.get("rating", {})
	if rd0.get("no_accuracy", false):
		parts["acc"] = -1.0
	else:
		parts["acc"] = clampf(float(st.get("hits", 0)) / float(shots) / 0.3, 0.0, 1.0) if shots >= 20 else 0.0
	var bt := int(st.get("bonus_total", 0))
	parts["bonus"] = float(st.get("bonus_done", 0)) / bt if bt > 0 else -1.0
	var w := {"time": 0.25, "hull": 0.3, "acc": 0.25, "bonus": 0.2}
	var sum := 0.0
	var wsum := 0.0
	for k: String in w:
		if float(parts[k]) >= 0.0:
			sum += float(parts[k]) * w[k]
			wsum += w[k]
	var r := clampi(int(round(1.0 + 9.0 * sum / maxf(wsum, 0.01))), 1, 10)
	var rd: Dictionary = m.get("rating", {})
	if rd.get("none", false):
		r = 0
	elif rd.has("fixed"):
		r = int(rd["fixed"])
	elif rd.has("min"):
		r = maxi(r, int(rd["min"]))
	return {"rating": r, "parts": parts}


## Text key of Дід's comment for a rating (two variants each).
static func comment_key(rating: int, variant: int) -> String:
	return "grade.%d.%d" % [clampi(rating, 1, 10), variant % 2 + 1]


# ------------------------------------------------------------------ checks

## Problems in the data (tests): unknown types, missing texts, bad refs.
static func validate() -> Array:
	var errs: Array = []
	var ids := mission_ids()
	if ids.is_empty():
		errs.append("no missions")
	var seen := {}
	for id: String in ids:
		if seen.has(id):
			errs.append("%s listed twice" % id)
		seen[id] = true
		var m := mission(id)
		if m.is_empty():
			errs.append("%s: no data" % id)
			continue
		if m.get("id", "") != id:
			errs.append("%s: id mismatch" % id)
		if not PLANE_IDS.has(m.get("plane", "")):
			errs.append("%s: unknown plane %s" % [id, m.get("plane", "")])
		if not _map_known(str(m.get("map", ""))):
			errs.append("%s: unknown map %s" % [id, m.get("map", "")])
		var texts: Array = [m.get("title", ""), plane_label(m)]
		if m.has("temp_note"):
			texts.append(m["temp_note"])
		var phases: Array = m.get("phases", [])
		if phases.is_empty():
			errs.append("%s: no phases" % id)
		for ph: Dictionary in phases:
			var objs: Array = ph.get("objectives", [])
			if objs.is_empty():
				errs.append("%s/%s: no objectives" % [id, ph.get("id", "?")])
			var ends := false
			for o: Dictionary in objs:
				if not o.get("type", "") in OBJ_TYPES:
					errs.append("%s: unknown objective %s" % [id, o.get("type", "")])
				if o.get("type", "") != "protect":
					ends = true
				texts.append(o.get("text", ""))
			if not ends:
				errs.append("%s/%s: only protect objectives (never ends)" % [id, ph.get("id", "?")])
			for sp: Dictionary in ph.get("spawn", []):
				if not ROLES.has(sp.get("role", "dogfighter")):
					errs.append("%s: unknown role %s" % [id, sp.get("role", "")])
				if sp.has("name"):
					texts.append(sp["name"])
		for o: Dictionary in m.get("bonus", []):
			if not o.get("type", "") in BONUS_TYPES:
				errs.append("%s: unknown bonus %s" % [id, o.get("type", "")])
			texts.append(o.get("text", ""))
		for a: Dictionary in m.get("allies", []):
			texts.append(a.get("name", ""))
		for t: String in texts:
			if t == "" or TranslationServer.translate(t) == t:
				errs.append("%s: text key %s has no translation" % [id, t])
	for a: Dictionary in acts():
		if TranslationServer.translate(a.get("title", "")) == a.get("title", ""):
			errs.append("act %s: title key has no translation" % a.get("id", "?"))
	return errs
