class_name CampaignRun
extends Node
## Runs one campaign mission (Campaign data) inside a CAMPAIGN match: spawns
## the allies and each phase's enemies, tracks the phase's objectives, fails
## the mission when the player is shot down, a protected object is lost or
## the phase's time runs out, and hands the results (with Дід's rating) to
## the game. Story events go out through `event` (the radio listens to it):
##   start, phase_<id>, obj_<phase id>_<n>, victory, defeat

signal event(name: String)

const END_DELAY_OK := 2.5
const END_DELAY_FAIL := 2.8
## The end waits at most this long (s) for the radio's last story lines.
const RADIO_WAIT_MAX := 12.0

var game: Node
var id := ""
var m := {}
var active := false
var phase_i := 0
var start_phase := 0
var phase_t := 0.0
var t := 0.0
## current phase's objectives: {o, done, failed, n, need, set: [Structure]}
var objs: Array = []
var bonus: Array = []
var result := "" # "", "done", "failed"
var fail_reason := ""
var _end_t := 0.0
var _radio_wait := 0.0
var _tags := {} # bot instance id -> tag
var _rng := RandomNumberGenerator.new()


func phase() -> Dictionary:
	var ph: Array = m.get("phases", [])
	return ph[phase_i] if phase_i < ph.size() else {}


func phase_count() -> int:
	return (m.get("phases", []) as Array).size()


## Start the mission (the match is already reset and the world built).
func begin(p_id: String, from_phase: int = 0) -> void:
	id = p_id
	m = Campaign.mission(id)
	_rng.randomize()
	active = true
	result = ""
	fail_reason = ""
	_radio_wait = 0.0
	t = 0.0
	_tags.clear()
	start_phase = clampi(from_phase, 0, maxi(0, phase_count() - 1))
	phase_i = start_phase
	_spawn_allies()
	bonus.clear()
	for o: Dictionary in m.get("bonus", []):
		bonus.append(_track(o))
	event.emit("start")
	_enter_phase(phase_i)


## Where the player should head first in a phase (the spawn turns the nose
## there): its first objective's point - the reach point, the centre of the
## targets, the marked spot, or where the enemies come from. INF = none.
func first_target(mission: Dictionary, ph_i: int) -> Vector3:
	var phs: Array = mission.get("phases", [])
	if phs.is_empty():
		return Vector3.INF
	var ph: Dictionary = phs[clampi(ph_i, 0, phs.size() - 1)]
	for o: Dictionary in ph.get("objectives", []):
		match o.get("type", ""):
			"reach":
				var at: Array = o.get("at", [0, 0])
				return Vector3(float(at[0]), 0.0, float(at[1]))
			"destroy", "protect":
				var c := Vector3.ZERO
				var n := 0
				for st in _targets(o.get("targets", {})):
					c += st.pos
					n += 1
				if n > 0:
					return c / n
		if o.has("mark"):
			var mk: Array = o["mark"]
			return Vector3(float(mk[0]), 0.0, float(mk[1]))
	for sp: Dictionary in ph.get("spawn", []):
		if int(sp.get("team", 1)) == 1:
			if sp.has("at"):
				var at2: Array = sp["at"]
				return Vector3(float(at2[0]), 0.0, float(at2[1]))
			return Vector3(0.0, 0.0, -Match.SPAWN_DIST)
	return Vector3.INF


func stop() -> void:
	active = false
	objs.clear()
	bonus.clear()


func _spawn_allies() -> void:
	var jet: Jet = game.jet
	var side := 1.0
	for a: Dictionary in m.get("allies", []):
		var off := jet.basis.x * 70.0 * side + jet.basis.z * 60.0
		var b: Jet = game.fleet.spawn_bot(0, float(a.get("skill", 0.6)), BotBrain.ESCORT, jet.position + off, jet.yaw)
		b.pilot = tr(a.get("name", ""))
		b.brain.escort_of = jet
		_tags[b.get_instance_id()] = "ally"
		side = -side


func _enter_phase(i: int) -> void:
	phase_i = i
	phase_t = 0.0
	var ph := phase()
	for sp: Dictionary in ph.get("spawn", []):
		_spawn(sp)
	objs.clear()
	for o: Dictionary in ph.get("objectives", []):
		objs.append(_track(o))
	event.emit("phase_" + str(ph.get("id", i)))


func _spawn(sp: Dictionary) -> void:
	var team := int(sp.get("team", 1))
	var role: int = Campaign.ROLES.get(sp.get("role", "dogfighter"), BotBrain.DOGFIGHTER)
	var n := int(sp.get("count", 1))
	for k in n:
		var p: Array = game.match_rules.spawn_point(team)
		var pos: Vector3 = p[0]
		if sp.has("at"):
			var at: Array = sp["at"]
			pos = Vector3(float(at[0]) + _rng.randf_range(-200, 200), pos.y, float(at[1]) + _rng.randf_range(-200, 200))
		var b: Jet = game.fleet.spawn_bot(team, float(sp.get("skill", 0.4)), role, pos, p[1])
		if sp.has("name"):
			b.pilot = tr(sp["name"])
		if role == BotBrain.ATTACKER:
			b.brain.ground_targets = game.bases.target_for
		_tags[b.get_instance_id()] = str(sp.get("tag", ""))


## Runtime state of an objective (targets snapshot at the phase start).
func _track(o: Dictionary) -> Dictionary:
	var st := {"o": o, "done": false, "failed": false, "n": 0, "need": int(o.get("count", 0)), "set": []}
	match o.get("type", ""):
		"destroy", "protect":
			st["set"] = _targets(o.get("targets", {}))
			if st["need"] <= 0 or o["type"] == "protect":
				st["need"] = (st["set"] as Array).size()
			st["need"] = mini(st["need"], (st["set"] as Array).size())
		"kill":
			if st["need"] <= 0:
				st["need"] = _alive_with_tag(str(o.get("tag", "")))
	return st


func _targets(f: Dictionary) -> Array:
	var out: Array = []
	var team := int(f.get("team", 1))
	var kinds: Array = f.get("kinds", [])
	var group := str(f.get("group", ""))
	for s in game.bases.structures:
		if not s.active or s.team != team:
			continue
		if group != "" and (not s is GroundForces.Unit or s.group != group):
			continue
		if not kinds.is_empty() and (not s is GroundForces.Unit or not s.uk in kinds):
			continue
		out.append(s)
	return out


func _alive_with_tag(tag: String) -> int:
	var n := 0
	for j: Jet in game.fleet.planes:
		if j.alive and j.team != 0 and (tag == "" or _tags.get(j.get_instance_id(), "") == tag):
			n += 1
	return n


func on_plane_killed(victim: Jet, killer: Jet) -> void:
	if not active or result != "" or victim == null or victim.team == 0:
		return
	var tag: String = _tags.get(victim.get_instance_id(), "")
	for list: Array in [objs, bonus]:
		for st: Dictionary in list:
			var o: Dictionary = st["o"]
			if o.get("type", "") != "kill" or st["done"]:
				continue
			if o.has("tag") and o["tag"] != tag:
				continue
			if o.get("by", "") == "player" and killer != game.jet:
				continue
			st["n"] += 1


func on_player_died() -> void:
	if active and result == "":
		_fail("C_FAIL_CRASHED")


func quit() -> void:
	if active and result == "":
		_fail("C_FAIL_QUIT")
		_end_t = 0.0


func _fail(reason: String) -> void:
	result = "failed"
	fail_reason = reason
	_end_t = END_DELAY_FAIL
	event.emit("defeat")


func _update_obj(st: Dictionary) -> void:
	var o: Dictionary = st["o"]
	match o.get("type", ""):
		"destroy":
			var dead := 0
			for s in st["set"]:
				if not s.active:
					dead += 1
			st["n"] = dead
			st["done"] = dead >= st["need"]
		"protect":
			var lost := 0
			for s in st["set"]:
				if not s.active:
					lost += 1
			st["n"] = lost
			st["failed"] = lost > int(o.get("max_lost", 0))
			st["done"] = not st["failed"]
		"reach":
			var at: Array = o.get("at", [0, 0])
			var d := Vector2(game.jet.position.x - float(at[0]), game.jet.position.z - float(at[1])).length()
			st["dist"] = d
			if d <= float(o.get("radius", 700.0)) and game.jet.alive:
				st["done"] = true
		"survive":
			st["done"] = phase_t >= float(o.get("seconds", 60.0))
		"kill":
			st["done"] = st["n"] >= maxi(1, st["need"])


func update(delta: float) -> void:
	if not active:
		return
	if result != "":
		# the radio finishes its story lines first (victory / defeat talk)
		if "radio" in game and game.radio != null and game.radio.story_busy() and _radio_wait < RADIO_WAIT_MAX:
			_radio_wait += delta
			return
		_end_t -= delta
		if _end_t <= 0.0:
			active = false
			game.campaign_finished(results())
		return
	t += delta
	phase_t += delta
	var all_done := true
	for i in objs.size():
		var st: Dictionary = objs[i]
		var was: bool = st["done"]
		_update_obj(st)
		if st["failed"]:
			_fail("C_FAIL_LOST")
			return
		if st["done"] and not was and st["o"].get("type", "") != "protect":
			event.emit("obj_%s_%d" % [phase().get("id", phase_i), i])
		if not st["done"]:
			all_done = false
	for st: Dictionary in bonus:
		if not st["done"] and st["o"].get("type", "") in ["kill", "destroy", "reach"]:
			_update_obj(st)
	var tl := float(phase().get("time_limit", 0.0))
	if tl > 0.0 and phase_t > tl and not all_done:
		_fail("C_FAIL_TIME")
		return
	if all_done:
		if phase_i + 1 < phase_count():
			_enter_phase(phase_i + 1)
		else:
			result = "done"
			_end_t = END_DELAY_OK
			event.emit("victory")


## Time left in the phase (-1 when it has no limit).
func time_left() -> float:
	var tl := float(phase().get("time_limit", 0.0))
	return maxf(0.0, tl - phase_t) if tl > 0.0 else -1.0


## Lines for the HUD: [text, done] of the current phase's objectives.
func hud_lines() -> Array:
	var out: Array = []
	for st: Dictionary in objs:
		var o: Dictionary = st["o"]
		var txt := Campaign.objective_text(o)
		match o.get("type", ""):
			"kill", "destroy":
				txt += "  %d/%d" % [mini(st["n"], st["need"]), st["need"]]
			"protect":
				txt += "  %d/%d" % [st["need"] - st["n"], st["need"]]
			"reach":
				txt += "  " + tr("C_HUD_DIST") % (float(st.get("dist", 0.0)) / 1000.0)
			"survive":
				txt = "%s %s" % [tr(o.get("text", "")), Campaign.fmt_time(float(o.get("seconds", 60.0)) - phase_t)]
		out.append([txt, st["done"] and o.get("type", "") != "protect"])
	return out


## World points to mark on screen: [position, kind] of the current
## objectives (reach point, the targets still standing, the protected ones).
func marks() -> Array:
	var out: Array = []
	for st: Dictionary in objs:
		var o: Dictionary = st["o"]
		match o.get("type", ""):
			"reach":
				if not st["done"]:
					var at: Array = o.get("at", [0, 0])
					var x := float(at[0])
					var z := float(at[1])
					# a point in the air at the player's height (never in the ground)
					var gy := Jet.ground.height(x, z) if Jet.ground != null else 0.0
					out.append([Vector3(x, maxf(gy + 150.0, game.jet.position.y), z), "reach"])
			"destroy", "protect":
				if st["done"] and o["type"] == "destroy":
					continue
				var c := Vector3.ZERO
				var n := 0
				for s in st["set"]:
					if s.active:
						c += s.pos
						n += 1
				if n > 0:
					out.append([c / n, o["type"]])
	return out


## Stats + rating for the result screen.
func results() -> Dictionary:
	var jet: Jet = game.jet
	var ok := result == "done"
	var bd := 0
	for st: Dictionary in bonus:
		var o: Dictionary = st["o"]
		match o.get("type", ""):
			"hull_above":
				st["done"] = ok and jet.health / jet.max_health >= float(o.get("value", 0.5))
			"time_under":
				st["done"] = ok and t <= float(o.get("seconds", 600.0))
		if st["done"]:
			bd += 1
	var st := {
		"time": t, "par": float(m.get("par_time", 540.0)), "hull": jet.health / jet.max_health if jet.alive else 0.0,
		"shots": jet.shots_fired, "hits": jet.shots_hit, "bonus_done": bd, "bonus_total": bonus.size(),
	}
	var r := Campaign.rate(m, st) if ok else {"rating": 0, "parts": {}}
	var bl: Array = []
	for b: Dictionary in bonus:
		bl.append([Campaign.objective_text(b["o"]), b["done"]])
	return {
		"id": id, "ok": ok, "reason": fail_reason, "phase": phase_i, "phases": phase_count(),
		"rating": r["rating"], "parts": r["parts"], "stats": st, "bonus": bl,
		"variant": _rng.randi() % 2,
	}
