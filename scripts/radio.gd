class_name Radio
extends Control
## Battle radio: short lines with the speaker's name and portrait at the
## top of the screen, under the objective line (clear of the HUD).
## Texts: locale/strings.csv, the structure: campaign/dialogues.json
## (tools/gen_locale.py makes both from docs/localization/{uk,en}/*.json).
##  - lines queue up and never overlap;
##  - on screen ~1 s per 15 letters, 2..6 s;
##  - story lines (the mission's script) always play; random pool lines
##    (DIALOGUES 0.1) only when the radio is free, never the same line
##    twice in a row;
##  - lines «(з землі)» / «(по радіо)» crackle (a burst of static).
## The radio waits while `hold` (the start countdown) and stops with the
## game's pause.

const DATA_PATH := "res://campaign/dialogues.json"
const GAP := 0.35 # s of silence between two lines

## speaker -> portrait colours [background, face, accent]
const LOOKS := {
	"DED": [Color(0.27, 0.33, 0.24), Color(0.86, 0.72, 0.6), Color(0.85, 0.85, 0.88)],
	"PELMEN": [Color(0.42, 0.3, 0.17), Color(0.95, 0.78, 0.62), Color(0.55, 0.36, 0.2)],
	"INIY": [Color(0.2, 0.32, 0.5), Color(0.9, 0.8, 0.72), Color(0.88, 0.95, 1.0)],
	"LIDA": [Color(0.45, 0.22, 0.18), Color(0.93, 0.77, 0.66), Color(0.75, 0.32, 0.2)],
	"VARGA": [Color(0.3, 0.3, 0.33), Color(0.88, 0.74, 0.62), Color(0.2, 0.18, 0.16)],
	"BARON": [Color(0.16, 0.14, 0.14), Color(0.86, 0.72, 0.62), Color(0.95, 0.95, 0.95)],
	"KORNIYCHUK": [Color(0.12, 0.18, 0.36), Color(0.86, 0.72, 0.62), Color(0.9, 0.8, 0.35)],
	"RADIO_KORVEN": [Color(0.4, 0.33, 0.2), Color(0.75, 0.6, 0.4), Color(0.95, 0.85, 0.5)],
}

static var data := {}

var game: Node
var queue: Array = [] # entries: {who, text, note, noise, story}
var cur := {} # the line on screen ({} = none)
var cur_t := 0.0
var cur_dur := 0.0
var gap_t := 0.0
var hold := false
var played: Array = [] # text keys, in order (tests)
var _last := {} # pool trigger -> last text key
var _rng := RandomNumberGenerator.new()
var s := 1.0


static func load_data() -> Dictionary:
	if data.is_empty():
		var f := FileAccess.open(DATA_PATH, FileAccess.READ)
		if f != null:
			var d: Variant = JSON.parse_string(f.get_as_text())
			if d is Dictionary:
				data = d
		if data.is_empty():
			push_warning("Radio: %s missing or broken" % DATA_PATH)
	return data


## The mission's dialogue block (briefing, radio, after_landing).
static func mission(id: String) -> Dictionary:
	return load_data().get("missions", {}).get(id, {})


## Seconds a line stays on screen: ~1 s per 15 letters, 2..6 s.
static func duration(text: String) -> float:
	return clampf(text.length() / 15.0, 2.0, 6.0)


## «ДІД (тихо)»: the name and its note.
static func speaker_label(e: Dictionary) -> String:
	if str(e.get("who", "")) == "CAPTION":
		return "" # a caption: no speaker
	var t := TranslationServer.translate("C_NAME_" + str(e.get("who", "")))
	if e.has("note"):
		t += " " + TranslationServer.translate(e["note"])
	return t


# ------------------------------------------------------------------ battle

## The mission this radio plays (empty = none: free flight, menus).
var mission_id := ""
var _cd := {} # pool trigger -> s until it may sound again
var _said := {} # one-off triggers already said this mission
var _scan_t := 0.0
## How often a pool trigger may sound (s).
const COOLDOWN := {"player_hit": 7.0, "enemy_on_tail": 12.0, "low_altitude": 10.0, "player_kill": 4.0, "pelmen_kill": 6.0}
const TAIL_RANGE := 600.0 # m: an enemy this close behind, nose on you
const LOW_ALT := 120.0 # m over the ground, going down


## A mission starts (before its «start» event).
func begin(id: String) -> void:
	clear()
	played.clear()
	mission_id = id
	_last.clear()
	_cd.clear()
	_said.clear()


func end() -> void:
	clear()
	mission_id = ""


## Ally callsigns flying now (DID / PELMEN / ...), by the pilot's name.
func allies_alive() -> Array:
	var out: Array = []
	if game == null:
		return out
	for pl: Jet in game.fleet.planes:
		if pl.alive and pl != game.jet and pl.team == game.jet.team:
			for id in ["DED", "PELMEN"]:
				if pl.pilot == tr("C_NAME_" + id):
					out.append(id)
	return out


## Who may say a pool line: Дід always (from the ground too), the player,
## the allies in the air.
func _voices(want: Array) -> Array:
	var al := allies_alive()
	var out: Array = []
	for w in want:
		if w == "DED" or w == "INIY" or al.has(w):
			out.append(w)
	return out


func _pool(trigger: String, want: Array, force: bool = false) -> String:
	if mission_id == "" or _cd.get(trigger, 0.0) > 0.0:
		return ""
	var v := _voices(want)
	if v.is_empty():
		return ""
	var k := say_pool(trigger, v, force)
	if k != "":
		_cd[trigger] = COOLDOWN.get(trigger, 0.0)
	return k


## CampaignRun.event: start, phase_<id>, obj_<phase>_<n>, victory, defeat.
func on_campaign_event(name: String) -> void:
	if mission_id == "":
		return
	if name == "defeat" and not mission_event(mission_id, "defeat"):
		_pool("mission_failed", ["DED"], true)
	elif name != "defeat":
		mission_event(mission_id, name)


func on_plane_killed(victim: Jet, killer: Jet) -> void:
	if mission_id == "" or game == null or victim == null or killer == null:
		return
	var me: Jet = game.jet
	if victim.team == me.team:
		return
	if killer == me:
		_pool("player_kill", ["DED", "PELMEN"])
	elif killer.pilot == tr("C_NAME_PELMEN"):
		if on_tail(victim):
			_pool("saved_by_pelmen", ["PELMEN"], true)
		else:
			_pool("pelmen_kill", ["PELMEN"])


func on_player_hit(_amount: float) -> void:
	if mission_id != "" and game.jet.alive:
		_pool("player_hit", ["DED", "PELMEN"])


## The player is down: Пельмень calls out (a story line: never dropped).
func on_player_died() -> void:
	if mission_id == "":
		return
	var keep: Array = []
	for e: Dictionary in queue:
		if e.get("story", false):
			keep.append(e)
	queue = keep
	_pool("player_crashed", ["PELMEN"], true)


## An enemy close behind the player with its nose on him.
func on_tail(e: Jet) -> bool:
	var me: Jet = game.jet
	if not e.alive or e.team == me.team:
		return false
	var rel := me.position - e.position
	var d := rel.length()
	if d > TAIL_RANGE or d < 1.0:
		return false
	return me.forward3().dot(rel / d) > 0.5 and e.forward3().dot(rel / d) > 0.85


## Watches the battle a few times a second for the pool's triggers.
func scan(delta: float) -> void:
	for k in _cd.keys():
		_cd[k] = maxf(0.0, _cd[k] - delta)
	if mission_id == "" or hold:
		return
	_scan_t -= delta
	if _scan_t > 0.0:
		return
	_scan_t = 0.25
	var me: Jet = game.jet
	if not me.alive:
		return
	# one-off: said once a mission (retried while the radio is busy)
	if not _said.has("hull_low") and me.health < me.max_health * 0.3:
		if _pool("hull_low", ["DED", "INIY"]) != "":
			_said["hull_low"] = true
	if not _said.has("missile_out") and game.missiles.ammo <= 0 and _said.has("had_missiles"):
		if _pool("missile_out", ["INIY"]) != "":
			_said["missile_out"] = true
	if game.missiles.ammo > 0:
		_said["had_missiles"] = true
	for e: Jet in game.fleet.planes:
		if on_tail(e):
			_pool("enemy_on_tail", ["DED", "PELMEN"])
			break
	if Jet.ground != null:
		var agl := me.position.y - Jet.ground.height(me.position.x, me.position.z)
		if agl < LOW_ALT and me.forward3().y < -0.05:
			_pool("low_altitude", ["DED"])


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	load_data()
	_rng.randomize()


func clear() -> void:
	queue.clear()
	cur = {}
	gap_t = 0.0


## Nothing on screen and nothing waiting.
func idle() -> bool:
	return cur.is_empty() and queue.is_empty()


## A story line is on screen or waiting (the mission end waits for it).
func story_busy() -> bool:
	if cur.get("story", false):
		return true
	for e: Dictionary in queue:
		if e.get("story", false):
			return true
	return false


## Story lines: always queued, in order.
func say_lines(lines: Array) -> void:
	for l: Dictionary in lines:
		if l.has("text"):
			var e := l.duplicate()
			e["story"] = true
			queue.append(e)


## The mission's radio for a trigger (start, victory, ...); false = none.
func mission_event(mission_id: String, trigger: String) -> bool:
	var lines: Array = mission(mission_id).get("radio", {}).get(trigger, [])
	if lines.is_empty():
		return false
	say_lines(lines)
	return true


## A random line from the common pool (DIALOGUES 0.1) by one of `who`
## (empty = anyone); dropped when the radio is busy unless `force`.
## Returns the text key queued ("" = none).
func say_pool(trigger: String, who: Array = [], force: bool = false) -> String:
	if not force and not idle():
		return ""
	var sets: Array = []
	for st: Dictionary in load_data().get("pool", {}).get(trigger, []):
		if who.is_empty() or who.has(st.get("who", "")):
			sets.append(st)
	if sets.is_empty():
		return ""
	var st: Dictionary = sets[_rng.randi() % sets.size()]
	var keys: Array = st.get("lines", []).duplicate()
	if keys.size() > 1:
		keys.erase(_last.get(trigger, ""))
	var k: String = keys[_rng.randi() % keys.size()]
	_last[trigger] = k
	queue.append({"who": st["who"], "text": k, "story": force})
	return k


func _process(delta: float) -> void:
	if hold:
		return
	if not cur.is_empty():
		cur_t += delta
		if cur_t >= cur_dur:
			cur = {}
			gap_t = GAP
		queue_redraw()
		return
	if gap_t > 0.0:
		gap_t -= delta
		return
	if queue.is_empty():
		return
	cur = queue.pop_front()
	cur_t = 0.0
	cur_dur = duration(tr(cur["text"]))
	played.append(cur["text"])
	Sfx.play("radio_on", -6.0)
	if cur.get("noise", false):
		Sfx.play("radio_static", -9.0)
	queue_redraw()


func box_rect() -> Rect2:
	var vs := get_viewport_rect().size
	s = clampf(vs.y / 720.0, 0.6, 3.0)
	var w := minf(vs.x * 0.44, 660.0 * s)
	return Rect2(Vector2(vs.x * 0.5 - w * 0.5, 84.0 * s), Vector2(w, 88.0 * s))


func _draw() -> void:
	if cur.is_empty():
		return
	var r := box_rect()
	# slide / fade in and out
	var a := clampf(minf(cur_t, cur_dur - cur_t) / 0.18, 0.0, 1.0)
	draw_line_box(self, r, cur, s, a, cur_t)


## The line box (also the briefing's): portrait left, name, the text.
static func draw_line_box(ci: CanvasItem, r: Rect2, e: Dictionary, s: float, alpha: float = 1.0, t: float = 0.0, max_lines: int = 2) -> void:
	UI.panel(ci, r, s, Color(0.03, 0.05, 0.12, 0.82 * alpha), Color(UI.BORDER, alpha))
	var ps := r.size.y - 12.0 * s
	var pr := Rect2(r.position + Vector2(6, 6) * s, Vector2(ps, ps))
	var x := r.position.x + 18.0 * s
	if str(e.get("who", "")) != "CAPTION": # a caption has no portrait
		draw_portrait(ci, pr, str(e.get("who", "")), s, alpha, t if e.get("noise", false) else -1.0)
		x = pr.end.x + 12.0 * s
	var w := r.end.x - x - 12.0 * s
	UI.text(ci, Vector2(x, r.position.y + 22.0 * s), speaker_label(e), 13.0 * s, Color(UI.GOLD, alpha), HORIZONTAL_ALIGNMENT_LEFT, w)
	UI.text_wrap(ci, Vector2(x, r.position.y + 45.0 * s), TranslationServer.translate(e.get("text", "")), 16.0 * s, Color(UI.TEXT, alpha), w, HORIZONTAL_ALIGNMENT_LEFT, max_lines, 1)


## A pixel placeholder portrait: the speaker's colours, a simple face,
## the initial. `noise_t` >= 0 = radio static over it.
static func draw_portrait(ci: CanvasItem, r: Rect2, who: String, s: float, alpha: float = 1.0, noise_t: float = -1.0) -> void:
	var lk: Array = LOOKS.get(who, [Color(0.25, 0.27, 0.32), Color(0.85, 0.72, 0.62), Color(0.6, 0.6, 0.65)])
	r = Rect2(r.position.round(), r.size.round())
	ci.draw_rect(r, Color(lk[0], alpha))
	var u := r.size.x / 8.0
	var face := Rect2(r.position + Vector2(2, 2) * u, Vector2(4, 5) * u)
	ci.draw_rect(face, Color(lk[1], alpha))
	ci.draw_rect(Rect2(r.position + Vector2(2, 1.5) * u, Vector2(4, 1) * u), Color(lk[2], alpha)) # cap / hair
	ci.draw_rect(Rect2(r.position + Vector2(3, 4) * u, Vector2(0.7, 0.7) * u), Color(0, 0, 0, alpha))
	ci.draw_rect(Rect2(r.position + Vector2(4.3, 4) * u, Vector2(0.7, 0.7) * u), Color(0, 0, 0, alpha))
	ci.draw_rect(Rect2(r.position + Vector2(1, 7) * u, Vector2(6, 1) * u), Color(lk[2], alpha * 0.8)) # collar
	var ini := TranslationServer.translate("C_NAME_" + who).left(1)
	UI.text(ci, r.position + Vector2(r.size.x - 2.0 * u, r.size.y - 1.2 * u), ini, 11.0 * s, Color(1, 1, 1, alpha * 0.85), HORIZONTAL_ALIGNMENT_CENTER, 2.0 * u)
	if noise_t >= 0.0:
		# radio static: flickering bright rows
		var rows := int(r.size.y / maxf(1.0, roundf(2.0 * s)))
		for i in rows:
			var h := fmod(sin(float(i) * 12.9898 + floorf(noise_t * 14.0) * 78.233) * 43758.5453, 1.0)
			if absf(h) > 0.8:
				ci.draw_rect(Rect2(Vector2(r.position.x, r.position.y + i * roundf(2.0 * s)), Vector2(r.size.x, roundf(2.0 * s))), Color(1, 1, 1, 0.25 * alpha))
	UI.frame(ci, r, s, Color(0, 0, 0, 0.6 * alpha))
