class_name CampaignUI
extends Control
## Full-resolution campaign screens in the shared pixel UI style:
##  campaign - the acts (tabs) with their days and missions: open / new /
##             locked, Дід's best rating per mission
##  briefing - Дід's board: the map of the battle area with the start and
##             the objectives marked, the mission's plane, time of day,
##             objectives by phase, bonus objectives; BACK / TO BATTLE; the
##             briefing talk (DIALOGUES.md) in a strip over the board's foot:
##             a tap = the next line, SKIP; then a TALK button replays it
##  result   - mission done / failed; Дід's rating 1..10 with his comment and
##             what it was made of (time, hull, accuracy, bonus objectives);
##             NEXT / RETRY / RETRY FROM PHASE / TO CAMPAIGN
##  hangar   - Ліда's hangar: the campaign's planes (the fighter with the
##             number 7, the attacker); her upgrades come later (stage 8)
## The game passes callables in `info` (on_back, on_open, on_start, ...).

var s := 1.0
var page := ""
var info := {}
var act := 0
var _buttons: Array = [] # [Rect2, key, Callable]
var _t := 0.0
var _maps := {} # map key -> ImageTexture (briefing board)
var talk_i := 0 # the briefing talk: the line on screen (>= size = done)

const BOARD := Color(0.11, 0.2, 0.17, 0.97) # Дід's chalkboard
const BOARD_EDGE := Color(0.45, 0.32, 0.2)
const CHALK := Color(0.92, 0.94, 0.9)


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false


func show_page(p: String, p_info: Dictionary) -> void:
	page = p
	info = p_info
	_t = 0.0
	talk_i = 0
	visible = true
	if p == "campaign":
		var cur := Campaign.act_of(Campaign.current_id())
		act = info.get("act", maxi(0, cur))


func close() -> void:
	visible = false
	page = ""


func _process(delta: float) -> void:
	if visible:
		_t += delta
		queue_redraw()


func _txt(p: Vector2, t: String, size: float, col: Color = UI.TEXT, w: float = -1.0, al: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	UI.text(self, p, tr(t), size * s, col, al, w)


func _wrap(p: Vector2, t: String, size: float, col: Color, w: float, lines: int = 3) -> int:
	return UI.text_wrap(self, p, tr(t), size * s, col, w, HORIZONTAL_ALIGNMENT_LEFT, lines, 1)


func _button(r: Rect2, label: String, cb: Callable, kind: int = UI.NORMAL, size: float = 22.0) -> void:
	_buttons.append([r, label, cb])
	UI.button(self, r, tr(label), s, kind, size, label)


const BACKGROUNDS := {
	"campaign": "map_room", "briefing": "briefing", "result": "ded_office", "hangar": "hangar_night"
}
const UPGRADES := {
	"C_UP_ENGINE": preload("res://assets/ui/icons/upgrade_engine.png"),
	"C_UP_ARMOR": preload("res://assets/ui/icons/upgrade_armor.png"),
	"C_UP_GUNS": preload("res://assets/ui/icons/upgrade_guns.png"),
	"C_UP_MISSILES": preload("res://assets/ui/icons/upgrade_rockets.png")
}
var backdrop: Texture2D
var backdrop_page := ""

func _draw() -> void:
	var vs := get_viewport_rect().size
	s = clampf(vs.y / 720.0, 0.6, 3.0)
	_buttons.clear()
	if page != backdrop_page:
		backdrop_page = page
		backdrop = load("res://assets/backgrounds/scenes/bg_%s.png" % BACKGROUNDS.get(page,"map_room"))
	if backdrop:
		UI.backdrop(self,backdrop,vs)
	draw_rect(Rect2(Vector2.ZERO, vs), Color(0.04, 0.06, 0.11, 0.65))
	draw_set_transform(Vector2(0, UI.slide(_t, s)))
	match page:
		"campaign":
			_draw_campaign(vs)
		"briefing":
			_draw_briefing(vs)
		"result":
			_draw_result(vs)
		"hangar":
			_draw_hangar(vs)
	draw_set_transform(Vector2.ZERO)


func _header(vs: Vector2, title: String, sub: String) -> void:
	_txt(Vector2(40 * s, 58 * s), title, 40, UI.TEXT)
	if sub != "":
		_txt(Vector2(40 * s, 92 * s), sub, 18, UI.MUTED)


# ------------------------------------------------------------------ campaign

func _draw_campaign(vs: Vector2) -> void:
	_header(vs, "C_CAMPAIGN", "C_GAME_TITLE")
	var acts := Campaign.acts()
	var x0 := 40.0 * s
	var w := vs.x - 80.0 * s
	var tw := (w - 12.0 * s * (acts.size() - 1)) / maxf(1.0, acts.size())
	for i in acts.size():
		var r := Rect2(Vector2(x0 + i * (tw + 12 * s), 118 * s), Vector2(tw, 52 * s))
		var open := Campaign.act_unlocked(i)
		var kind := UI.SELECTED if i == act else (UI.NORMAL if open else UI.DISABLED)
		var ai := i
		_button(r, tr("C_ACT_N") % (i + 1), func() -> void: act = ai, kind, 20)
	if act >= acts.size():
		return
	var a: Dictionary = acts[act]
	var y := 196.0 * s
	_txt(Vector2(x0, y + 26 * s), tr("C_ACT_N") % (act + 1) + "  " + tr(a["title"]), 26, UI.GOLD)
	_txt(Vector2(x0, y + 26 * s), tr("C_DAYS") % a.get("days", ""), 18, UI.MUTED, w, HORIZONTAL_ALIGNMENT_RIGHT)
	y += 46 * s
	var rh := 72.0 * s
	for id: String in a["missions"]:
		var m := Campaign.mission(id)
		var open := Campaign.is_unlocked(id)
		var done := Campaign.is_done(id)
		var r := Rect2(Vector2(x0, y), Vector2(w, rh - 8 * s))
		var mid := id
		if open:
			_buttons.append([r, "m_" + id, func() -> void: (info["on_open"] as Callable).call(mid)])
		var cur := open and not done
		UI.panel(self, r, s, UI.NAVY_HI if cur else UI.NAVY, Color.WHITE if cur else UI.BORDER_DIM)
		var nb := Rect2(r.position + Vector2(8, 8) * s, Vector2(rh - 24 * s, rh - 24 * s))
		UI.panel(self, nb, s, UI.ORANGE if cur else Color(0.1, 0.13, 0.22), UI.ORANGE_HI if cur else UI.BORDER_DIM)
		_txt(Vector2(nb.position.x, nb.get_center().y + 10 * s), str(int(m.get("num", 0))), 28, UI.INK if cur else (UI.TEXT if open else UI.MUTED), nb.size.x, HORIZONTAL_ALIGNMENT_CENTER)
		var tx := nb.end.x + 18 * s
		_txt(Vector2(tx, r.position.y + 30 * s), "«%s»" % tr(m.get("title", "")), 24, UI.TEXT if open else UI.MUTED)
		_txt(Vector2(tx, r.position.y + 54 * s), tr("C_DAY") % int(m.get("day", 0)) + "   " + tr(Campaign.plane_label(m)), 16, UI.MUTED)
		var st := ""
		var col := UI.MUTED
		if not open:
			st = "C_LOCKED"
		elif done:
			var b := Campaign.best(id)
			st = tr("C_BEST") % b if b > 0 else tr("C_DONE_NO_RATING")
			col = UI.GOLD if b >= 8 else UI.TEXT
		else:
			st = "C_NEW"
			col = UI.ORANGE_HI
		_txt(Vector2(r.position.x, r.get_center().y + 8 * s), st, 20, col, r.size.x - 20 * s, HORIZONTAL_ALIGNMENT_RIGHT)
		y += rh
	_button(Rect2(Vector2(x0, vs.y - 74 * s), Vector2(220 * s, 54 * s)), "C_BACK", info.get("on_back", Callable()))


# ------------------------------------------------------------------ hangar

func _draw_hangar(vs: Vector2) -> void:
	_header(vs, "HANGAR", "C_HANGAR_SUB")
	var x0 := 40.0 * s
	var w := vs.x - 80.0 * s
	var top := 124.0 * s
	# Ліда and her word
	var lr := Rect2(Vector2(x0, top), Vector2(w, 120 * s))
	UI.panel(self, lr, s)
	var pr := Rect2(lr.position + Vector2(14, 12) * s, Vector2(96, 96) * s)
	Radio.draw_portrait(self,pr,"LIDA",s)
	_txt(Vector2(pr.end.x + 20 * s, lr.position.y + 40 * s), "C_NAME_LIDA_FULL", 24, UI.GOLD)
	_wrap(Vector2(pr.end.x + 20 * s, lr.position.y + 72 * s), "C_HANGAR_LIDA", 18, UI.TEXT, lr.end.x - pr.end.x - 40 * s, 2)
	# the campaign's planes
	var cards := [["fighter", "vireo"], ["attacker", "halberd"]]
	var cw := (w - 16 * s) / 2.0
	var cy := lr.end.y + 16 * s
	var ch := vs.y - cy - 150 * s
	for i in cards.size():
		var r := Rect2(Vector2(x0 + i * (cw + 16 * s), cy), Vector2(cw, ch))
		UI.panel(self, r, s, UI.NAVY)
		var pi := Planes.index_of(cards[i][1])
		var st := Planes.stats(pi, Profile.levels(pi))
		_txt(Vector2(r.position.x + 20 * s, r.position.y + 40 * s), Campaign.PLANE_LABELS[cards[i][0]], 28, UI.TEXT)
		_txt(Vector2(r.position.x + 20 * s, r.position.y + 68 * s), "C_HANGAR_NUM7" if i == 0 else "C_HANGAR_ATT", 16, UI.MUTED)
		var rows := [["C_UP_ENGINE", float(st["speed_mult"]) / 1.3], ["C_UP_ARMOR", float(st["hp"]) / 160.0], ["C_UP_GUNS", float(st["gun"]) / 1.6], ["C_UP_MISSILES", float(st["missiles"]) / 8.0]]
		var y := r.position.y + 100 * s
		for row: Array in rows:
			draw_texture_rect(UPGRADES[row[0]],Rect2(Vector2(r.position.x+16*s,y-6*s),Vector2(28,28)*s),false)
			_txt(Vector2(r.position.x + 52 * s, y + 14 * s), row[0], 16, UI.TEXT,132*s)
			var bar := Rect2(Vector2(r.position.x + 190 * s, y), Vector2(r.size.x - 220 * s, 16 * s))
			draw_rect(bar, Color(0.12, 0.15, 0.24))
			draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(float(row[1]), 0.05, 1.0), bar.size.y)), UI.GOLD)
			y += 32 * s
	# the upgrades are not there yet: say so plainly
	var nr := Rect2(Vector2(x0, vs.y - 128 * s), Vector2(w, 40 * s))
	UI.panel(self, nr, s, Color(0.3, 0.2, 0.08, 0.9), UI.ORANGE)
	_txt(Vector2(nr.position.x + 16 * s, nr.position.y + 27 * s), tr("C_TEMP") + ": " + tr("C_HANGAR_TEMP"), 16, UI.ORANGE_HI, nr.size.x - 32 * s)
	_button(Rect2(Vector2(x0, vs.y - 74 * s), Vector2(220 * s, 54 * s)), "C_BACK", info.get("on_back", Callable()))


# ------------------------------------------------------------------ briefing

## Shaded relief of the battle area from the mountain heightmap (cached).
func _map_tex(mw: MountainWorld, half: float) -> ImageTexture:
	if mw == null or mw.hmap.is_empty():
		return null
	var key := mw.bake_key()
	if _maps.has(key):
		return _maps[key]
	var n := 160
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	var step := half * 2.0 / n
	for j in n:
		for i in n:
			var x := -half + (i + 0.5) * step
			var z := -half + (j + 0.5) * step
			var h := mw.height_raw(x, z)
			var c: Color
			if h < MountainWorld.WATER_Y:
				c = Color(0.16, 0.3, 0.45).lerp(Color(0.08, 0.16, 0.28), clampf((MountainWorld.WATER_Y - h) / 400.0, 0.0, 1.0))
			else:
				var hx := mw.height_raw(x + step, z) - mw.height_raw(x - step, z)
				var hz := mw.height_raw(x, z + step) - mw.height_raw(x, z - step)
				var shade := clampf(0.6 - (hx + hz) / (step * 3.0), 0.0, 1.0)
				var base := Color(0.9, 0.92, 0.88) if h < 320.0 else Color(0.5, 0.55, 0.56).lerp(Color(0.95, 0.96, 0.94), clampf((h - 320.0) / 2800.0, 0.0, 1.0))
				c = base * (0.35 + 0.8 * shade) if h >= 320.0 else base
			c = c.lerp(BOARD, 0.3) # chalk on the board
			img.set_pixel(i, j, c)
	var tex := ImageTexture.create_from_image(img)
	_maps[key] = tex
	return tex


func _draw_briefing(vs: Vector2) -> void:
	var m: Dictionary = info.get("mission", {})
	_header(vs, tr("C_MISSION_N") % int(m.get("num", 0)) + "  «" + tr(m.get("title", "")) + "»", "C_BRIEFING")
	_txt(Vector2(40 * s, 58 * s), tr("C_DAY") % int(m.get("day", 0)), 24, UI.GOLD, vs.x - 80 * s, HORIZONTAL_ALIGNMENT_RIGHT)
	# the board with the map
	var bs := minf(vs.y - 150 * s, vs.x * 0.42)
	var br := Rect2(Vector2(40 * s, 118 * s), Vector2(bs, bs))
	draw_rect(br.grow(8 * s), BOARD_EDGE)
	draw_rect(br, BOARD)
	var mr := br.grow(-18 * s)
	var half: float = info.get("half", 12000.0)
	var tex := _map_tex(info.get("mw", null), half)
	if tex != null:
		draw_texture_rect(tex, mr, false)
	UI.frame(self, mr, s, Color(CHALK, 0.6))
	var to_map := func(x: float, z: float) -> Vector2:
		return mr.position + Vector2((x + half) / (half * 2.0), (z + half) / (half * 2.0)) * mr.size
	# start: own airfield side
	var sp: Vector2 = to_map.call(0.0, 2400.0)
	draw_circle(sp, 9 * s, Color(0.4, 0.7, 1.0))
	_txt(sp + Vector2(14, 6) * s, "C_NAME_INIY", 14, Color(0.6, 0.85, 1.0))
	var n := 0
	for ph: Dictionary in m.get("phases", []):
		for o: Dictionary in ph.get("objectives", []):
			if not o.has("mark"):
				continue
			n += 1
			var p: Vector2 = to_map.call(float(o["mark"][0]), float(o["mark"][1]))
			var col := Color(0.45, 0.85, 1.0) if o.get("type", "") == "protect" else (Color(1.0, 0.85, 0.35) if o.get("type", "") == "reach" else Color(1.0, 0.45, 0.4))
			var d := 11.0 * s
			draw_line(p + Vector2(-d, -d), p + Vector2(d, d), col, 3.0 * s)
			draw_line(p + Vector2(-d, d), p + Vector2(d, -d), col, 3.0 * s)
			draw_arc(p, d * 1.6, 0, TAU, 20, col, 2.0 * s)
			_txt(p + Vector2(18, -10) * s, str(n), 16, col)
	# the right column: plane, conditions, objectives
	var x := br.end.x + 48 * s
	var w := vs.x - x - 40 * s
	var y := 140.0 * s
	var rows := [
		[tr(Campaign.plane_label(m)), tr("C_MISSILES_ROCKETS" if m.get("missiles", "") == "rockets" else "C_MISSILES_HOMING")],
		[tr("C_MAP_" + str(m.get("map_wanted", "mountains"))), tr("C_TIME_" + str(m.get("time", "day")))],
	]
	for r: Array in rows:
		_txt(Vector2(x, y), r[0], 20, UI.TEXT)
		_txt(Vector2(x, y), r[1], 18, UI.MUTED, w, HORIZONTAL_ALIGNMENT_RIGHT)
		y += 32 * s
	if m.get("map_wanted", "mountains") != "mountains":
		_txt(Vector2(x, y), "C_MAP_TEMP", 14, UI.MUTED)
		y += 26 * s
	y += 14 * s
	_txt(Vector2(x, y), "C_OBJECTIVES", 22, UI.GOLD)
	y += 34 * s
	n = 0
	var phases: Array = m.get("phases", [])
	for pi in phases.size():
		var ph: Dictionary = phases[pi]
		for o: Dictionary in ph.get("objectives", []):
			var t := Campaign.objective_text(o)
			if o.has("mark"):
				n += 1
				t = "%d. %s" % [n, t]
			else:
				t = "-  " + t
			if phases.size() > 1:
				t = tr("C_PHASE_N") % (pi + 1) + ":  " + t
			_txt(Vector2(x, y), t, 18, UI.TEXT)
			y += 28 * s
		if float(ph.get("time_limit", 0.0)) > 0.0:
			_txt(Vector2(x + 24 * s, y), tr("C_TIME_LIMIT") % Campaign.fmt_time(float(ph["time_limit"])), 15, UI.RED)
			y += 26 * s
	var bl: Array = m.get("bonus", [])
	if not bl.is_empty():
		y += 10 * s
		_txt(Vector2(x, y), "C_BONUS", 20, UI.GOLD)
		y += 30 * s
		for o: Dictionary in bl:
			_txt(Vector2(x, y), "+  " + Campaign.objective_text(o), 16, UI.MUTED)
			y += 26 * s
	if m.has("temp_note"):
		y += 8 * s
		UI.panel(self, Rect2(Vector2(x, y), Vector2(w, 58 * s)), s, Color(0.25, 0.14, 0.06, 0.8), Color(UI.ORANGE, 0.7))
		_txt(Vector2(x + 12 * s, y + 22 * s), "C_TEMP", 14, UI.ORANGE_HI)
		_wrap(Vector2(x + 12 * s, y + 44 * s), m["temp_note"], 14, UI.TEXT, w - 24 * s, 1)
	var bw := 240.0 * s
	_button(Rect2(Vector2(vs.x - 40 * s - bw, vs.y - 74 * s), Vector2(bw, 54 * s)), "C_TO_BATTLE", info.get("on_start", Callable()), UI.PRIMARY, 24)
	_button(Rect2(Vector2(vs.x - 60 * s - bw * 2.0 + 40 * s, vs.y - 74 * s), Vector2(bw - 40 * s, 54 * s)), "C_BACK", info.get("on_back", Callable()))
	_draw_talk(vs, Vector2(40 * s, vs.x - 60 * s - bw * 2.0 + 40 * s - 20 * s))


## The briefing talk: one line at a time in a strip at the foot of the
## board (x0..x1); a tap anywhere on it = the next line.
func talk_lines() -> Array:
	var m: Dictionary = info.get("mission", {})
	return Radio.mission(str(m.get("id", ""))).get("briefing", [])


func _draw_talk(vs: Vector2, xs: Vector2) -> void:
	var lines := talk_lines()
	if lines.is_empty():
		return
	if talk_i >= lines.size():
		_button(Rect2(Vector2(xs.x, vs.y - 74 * s), Vector2(200 * s, 54 * s)), "C_TALK", func() -> void: talk_i = 0)
		return
	var r := Rect2(Vector2(xs.x, vs.y - 168 * s), Vector2(xs.y - xs.x, 148 * s))
	var e: Dictionary = lines[talk_i]
	Radio.draw_line_box(self, r, e, s * 1.25, 1.0, 0.0, 3)
	# tap the strip = next; SKIP
	_buttons.append([r, "C_TALK_NEXT", func() -> void: talk_i += 1])
	var sk := Rect2(Vector2(r.end.x - 190 * s, r.end.y - 46 * s), Vector2(180 * s, 38 * s))
	_buttons.push_front([sk, "C_TALK_SKIP", func() -> void: talk_i = lines.size()])
	UI.button(self, sk, tr("C_TALK_SKIP"), s, UI.NORMAL, 15, "C_TALK_SKIP")
	_txt(Vector2(sk.position.x - 260 * s, sk.end.y - 12 * s), tr("C_TALK_HINT") % [talk_i + 1, lines.size()], 13, UI.MUTED, 250 * s, HORIZONTAL_ALIGNMENT_RIGHT)


# ------------------------------------------------------------------ result

func _draw_result(vs: Vector2) -> void:
	var r: Dictionary = info.get("res", {})
	var m := Campaign.mission(r.get("id", ""))
	var ok: bool = r.get("ok", false)
	_txt(Vector2(0, 72 * s), "C_RES_DONE" if ok else "C_RES_FAILED", 44, UI.GREEN if ok else UI.RED, vs.x, HORIZONTAL_ALIGNMENT_CENTER)
	_txt(Vector2(0, 108 * s), tr("C_MISSION_N") % int(m.get("num", 0)) + "  «" + tr(m.get("title", "")) + "»", 20, UI.MUTED, vs.x, HORIZONTAL_ALIGNMENT_CENTER)
	var pw := minf(vs.x - 80 * s, 1100 * s)
	var x0 := (vs.x - pw) * 0.5
	var top := 138.0 * s
	var ph := vs.y - top - 110 * s
	if ok and int(r.get("rating", 0)) > 0:
		var lw := pw * 0.52
		var lr := Rect2(Vector2(x0, top), Vector2(lw, ph))
		UI.panel(self, lr, s)
		_txt(Vector2(lr.position.x + 24 * s, top + 40 * s), "C_RATING", 22, UI.GOLD)
		var rating := int(r["rating"])
		# Дід's assessment
		var pr := Rect2(lr.position + Vector2(24 * s, 62 * s), Vector2(96, 96) * s)
		Radio.draw_portrait(self,pr,"DED",s)
		var shown := mini(rating, int(_t * 8.0))
		_txt(Vector2(pr.end.x + 24 * s, pr.position.y + 50 * s), tr("C_RATING_OF") % shown, 44, UI.GOLD if rating >= 8 else UI.TEXT)
		var cx := pr.end.x + 24 * s
		var cw := (lr.end.x - cx - 24 * s) / 10.0
		for i in 10:
			var c := Rect2(Vector2(cx + i * cw, pr.position.y + 70 * s), Vector2(cw - 4 * s, 18 * s))
			draw_rect(c, UI.GOLD if i < shown else Color(0.15, 0.18, 0.26))
		var ck := Campaign.comment_key(rating, int(r.get("variant", 0)))
		_wrap(Vector2(lr.position.x + 24 * s, pr.end.y + 44 * s), "«" + tr(ck) + "»", 20, UI.TEXT, lw - 48 * s, 4)
		var best := Campaign.best(r["id"])
		var bt := tr("C_BEST_RATING") % best
		if r.get("new_best", false):
			bt = tr("C_NEW_BEST") + "   " + bt
		_txt(Vector2(lr.position.x + 24 * s, lr.end.y - 22 * s), bt, 16, UI.GOLD if r.get("new_best", false) else UI.MUTED)
		# breakdown
		var rr := Rect2(Vector2(lr.end.x + 16 * s, top), Vector2(pw - lw - 16 * s, ph))
		UI.panel(self, rr, s)
		var st: Dictionary = r.get("stats", {})
		var parts: Dictionary = r.get("parts", {})
		var lines := [
			["C_R_TIME", Campaign.fmt_time(float(st.get("time", 0.0))), parts.get("time", -1.0)],
			["C_R_HULL", "%d%%" % int(round(float(st.get("hull", 0.0)) * 100.0)), parts.get("hull", -1.0)],
			["C_R_ACC", "%d%%" % int(round(float(st.get("hits", 0)) * 100.0 / maxf(1.0, float(st.get("shots", 0))))), parts.get("acc", -1.0)],
			["C_R_BONUS", "%d/%d" % [int(st.get("bonus_done", 0)), int(st.get("bonus_total", 0))], parts.get("bonus", -1.0)],
		]
		var y := top + 44 * s
		var bwid := rr.size.x - 48 * s
		for l: Array in lines:
			_txt(Vector2(rr.position.x + 24 * s, y), l[0], 18, UI.TEXT)
			_txt(Vector2(rr.position.x + 24 * s, y), l[1], 18, UI.MUTED, bwid, HORIZONTAL_ALIGNMENT_RIGHT)
			var f := float(l[2])
			draw_rect(Rect2(Vector2(rr.position.x + 24 * s, y + 10 * s), Vector2(bwid, 8 * s)), Color(0.12, 0.15, 0.22))
			if f >= 0.0:
				draw_rect(Rect2(Vector2(rr.position.x + 24 * s, y + 10 * s), Vector2(bwid * f, 8 * s)), UI.BLUE)
			y += 52 * s
		for b: Array in r.get("bonus", []):
			_txt(Vector2(rr.position.x + 24 * s, y), ("+ " if b[1] else "-  ") + b[0], 15, UI.GREEN if b[1] else UI.MUTED)
			y += 24 * s
	else:
		var cr := Rect2(Vector2(x0 + pw * 0.2, top + 30 * s), Vector2(pw * 0.6, 150 * s))
		UI.panel(self, cr, s)
		if ok:
			_txt(Vector2(cr.position.x, cr.get_center().y + 8 * s), "C_NO_RATING", 22, UI.TEXT, cr.size.x, HORIZONTAL_ALIGNMENT_CENTER)
		else:
			_txt(Vector2(cr.position.x, cr.position.y + 60 * s), r.get("reason", ""), 26, UI.RED, cr.size.x, HORIZONTAL_ALIGNMENT_CENTER)
			if int(r.get("phases", 1)) > 1:
				_txt(Vector2(cr.position.x, cr.position.y + 104 * s), tr("C_PHASE_N") % (int(r.get("phase", 0)) + 1) + " / %d" % int(r.get("phases", 1)), 18, UI.MUTED, cr.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	# buttons
	var bw := 250.0 * s
	var by := vs.y - 80 * s
	var bx := vs.x - 40 * s - bw
	if ok and info.get("on_next", Callable()).is_valid():
		_button(Rect2(Vector2(bx, by), Vector2(bw, 56 * s)), "C_NEXT", info["on_next"], UI.PRIMARY, 24)
		bx -= bw + 16 * s
	if not ok and int(r.get("phase", 0)) > 0:
		_button(Rect2(Vector2(bx, by), Vector2(bw, 56 * s)), tr("C_RETRY_PHASE") % (int(r["phase"]) + 1), info.get("on_retry_phase", Callable()), UI.PRIMARY, 22)
		bx -= bw + 16 * s
	_button(Rect2(Vector2(bx, by), Vector2(bw, 56 * s)), "C_RETRY", info.get("on_retry", Callable()), UI.PRIMARY if not ok and int(r.get("phase", 0)) == 0 else UI.NORMAL, 22)
	_button(Rect2(Vector2(40 * s, by), Vector2(bw, 56 * s)), "C_TO_CAMPAIGN", info.get("on_back", Callable()))


# ------------------------------------------------------------------ input

func _input(event: InputEvent) -> void:
	if not visible:
		return
	var p := Vector2.INF
	if event is InputEventScreenTouch and event.pressed:
		p = event.position
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and event.device != InputEvent.DEVICE_ID_EMULATION:
		p = event.position
	if p == Vector2.INF:
		return
	p.y -= UI.slide(_t, s)
	for b in _buttons:
		if (b[0] as Rect2).has_point(p):
			Sfx.play("ui")
			UI.press(b[1])
			var cb: Callable = b[2]
			if cb.is_valid():
				cb.call_deferred()
			get_viewport().set_input_as_handled()
			return
