class_name PhysicsPanel
extends Control
## Free flight («Вільний політ», a temporary tuning mode): the «ФІЗИКА»
## button at the top, the live data box (speed, height, bank, G, turn
## rate) and the Physics panel on the right half: sliders for every number
## that shapes the feel (FlightTuning), the steering mode switch (classic /
## WT), a pause switch, target bots, «Скинути до стандартних», «Зберегти
## як мій пресет» (user:// + the clipboard, res://config in the editor),
## «Мій пресет» (load it) and «Застосувати для всієї гри» (user://, read at
## every start). Changes act at once; the game keeps flying unless paused.
## The joystick (left) stays usable while the panel is open.

signal changed(var_name: String)
signal targets_toggled(on: bool)
signal pause_toggled(on: bool)
signal applied

## Row: the top band (name, slider) and the hint line size under it.
const ROW_H := 58.0
const HINT_SIZE := 13.0

## [group title, rows]; a row is a FlightTuning var name, or
## [classic var, WT var] (the one of the active steering mode).
const GROUPS := [
	["КРЕН", ["roll_rate_deg", "roll_accel_deg", "roll_gain", "roll_curve"]],
	["ТАНГАЖ (НІС ВГОРУ-ВНИЗ)", [["pitch_rate_deg", "wt_pull_rate_deg"], "pitch_accel_deg", "g_mult"]],
	["ПОВОРОТ", [["turn_rate_deg", "wt_turn_gain"], "turn_bleed", "climb_bleed", "dive_gain"]],
	["АВТОВИРІВНЮВАННЯ", ["auto_level", ["level_gain", "wt_level_gain"], ["level_rate_deg", "wt_level_rate_deg"]]],
	["ВАГА", ["mass", "inertia", "response"]],
	["ДВИГУН", ["thrust", "top_speed"]],
	["КАМЕРА", ["cam_distance", "cam_height_deg", "plane_screen_y", "follow", "roll_follow", "view_down_deg", "view_up_deg"]],
	["ДЖОЙСТИК", ["stick_size", "dead_zone", "curve", "stick_full"]],
	["РЕЖИМ WT: ДЕТАЛІ", ["wt_bank_side_deg", "wt_bank_low_deg", "wt_push_rate_deg", "wt_dive_max_deg", "wt_align_deg"]],
	["КЛАСИЧНИЙ: ДЕТАЛІ", ["bank_max_deg", "turn_shape", "climb_deg", "dive_deg", "path_gain", "release_rate_deg"]],
]

## Short Ukrainian names for the rows (the long ones are in the cfg file).
const NAMES := {
	"roll_rate_deg": "Макс. швидкість крену, °/с",
	"roll_accel_deg": "Інерція набору й гасіння крену, °/с²",
	"roll_gain": "Жорсткість крену (підхід до потрібного)",
	"roll_curve": "Крива чутливості крену (класичний)",
	"pitch_rate_deg": "Швидкість носа вгору-вниз, °/с",
	"wt_pull_rate_deg": "Сила тяги: швидкість носа, °/с",
	"pitch_accel_deg": "Інерція носа, °/с²",
	"g_mult": "Макс. перевантаження, ×",
	"turn_rate_deg": "Підсилення повороту: °/с на повному нахилі",
	"wt_turn_gain": "Підсилення повороту вбік, ×",
	"turn_bleed": "Втрата швидкості в повороті, ×",
	"climb_bleed": "Втрата швидкості в наборі, ×",
	"dive_gain": "Приріст швидкості в піке, ×",
	"auto_level": "Автовирівнювання",
	"level_gain": "Сила вирівнювання",
	"wt_level_gain": "Сила вирівнювання",
	"level_rate_deg": "Швидкість вирівнювання, °/с",
	"wt_level_rate_deg": "Швидкість вирівнювання, °/с",
	"mass": "Маса, ×",
	"inertia": "Інерція літака, ×",
	"response": "Швидкість реакції, ×",
	"thrust": "Тяга, ×",
	"top_speed": "Максимальна швидкість, ×",
	"cam_distance": "Відстань камери, ×",
	"cam_height_deg": "Висота камери, °",
	"plane_screen_y": "Літак на екрані (частка висоти)",
	"follow": "Плавність: як тісно йде за носом",
	"roll_follow": "Нахил разом із літаком, %",
	"view_down_deg": "Обмеження в піке, °",
	"view_up_deg": "Обмеження в наборі, °",
	"stick_size": "Розмір джойстика (частка висоти)",
	"dead_zone": "Мертва зона",
	"curve": "Крива чутливості",
	"stick_full": "Повне відхилення на частці радіуса",
	"wt_bank_side_deg": "Нахил: джойстик вбік, °",
	"wt_bank_low_deg": "Нахил: вниз-вбік, °",
	"wt_push_rate_deg": "Вниз: швидкість носа, °/с",
	"wt_dive_max_deg": "Найкрутіше піке, °",
	"wt_align_deg": "Тягне, коли нахил ближче за, °",
	"wt_release_rate_deg": "Відпустив: ніс до горизонту, °/с",
	"bank_max_deg": "Нахил на повному відхиленні, °",
	"turn_shape": "Форма повороту від нахилу",
	"climb_deg": "Кут набору, °",
	"dive_deg": "Кут піке, °",
	"path_gain": "Жорсткість виходу на кут",
	"release_gain": "Відпустив: згасання набору",
	"release_rate_deg": "Ніс при малому відхиленні, °/с",
	"sag_deg": "Відпустив у нахилі: ніс опускається, °",
}

## One line under each slider: what it does, and what the pilot feels with
## it turned up (більше) or down (менше).
const HINTS := {
	"roll_rate_deg": "Як швидко літак кладеться на крило. Більше: різкі перекладки з крила на крило. Менше: крен лінивий, у поворот входить повільно.",
	"roll_accel_deg": "Як швидко крен рушає й зупиняється. Більше: різкий старт і стоп, «цифрово». Менше: м'яко, як важкий літак, крен трохи «доїжджає».",
	"roll_gain": "Як рішуче крен виходить на потрібний кут. Більше: точно й жорстко, може смикатися. Менше: м'якше, але крен «пливе» й недотягує.",
	"roll_curve": "Класичний: як нахил залежить від джойстика. Більше: малі рухи дають ледь помітний нахил, точніше цілитися. Менше: легкий рух — уже великий нахил.",
	"pitch_rate_deg": "Класичний: найбільша швидкість носа вгору-вниз. Більше: швидко виходиш у набір чи піке. Менше: ніс ходить повільно й плавно.",
	"wt_pull_rate_deg": "Як сильно літак тягне ніс на повному відхиленні: це і поворот, і петля. Більше: тугіші віражі й швидша петля. Менше: широкі ліниві повороти, довга петля.",
	"pitch_accel_deg": "Як швидко ніс рушає й зупиняється. Більше: ніс відгукується миттєво. Менше: ніс «важкий», рушає із запізненням і плавно доходить.",
	"g_mult": "Межа перевантаження літака. Більше: на швидкості можна тягнути тугіше, але й швидкість тане сильніше. Менше: літак «не довертає», повороти ширші.",
	"turn_rate_deg": "Класичний: швидкість повороту на повному нахилі. Більше: розвертаєшся швидко. Менше: широкі плавні повороти.",
	"wt_turn_gain": "WT: множник тяги, коли тягнеш убік. Більше: поворот тугіший, ніж петля. Менше: поворот ширший. Петлю вгору не змінює.",
	"turn_bleed": "Скільки швидкості з'їдає тугий поворот. Більше: швидкість тане, треба берегти енергію. Менше: крутиш майже без втрат, аркадно.",
	"climb_bleed": "Скільки швидкості губиш, коли летиш угору. Більше: у наборі й петлі швидко гальмуєш, ближче до звалювання. Менше: літак лізе вгору майже без втрат.",
	"dive_gain": "Як сильно піке розганяє літак. Більше: у піке швидко набираєш швидкість. Менше: піке майже не розганяє.",
	"auto_level": "Так: відпустив джойстик — літак сам вирівнює крила, а ніс лишається, як був (піке триває, набір теж). Ні: крила лишаються в тому нахилі, як залишив.",
	"level_gain": "Як м'яко крила підходять до горизонту, коли відпустив. Більше: вирівнюється рішуче й точно. Менше: плавно «доповзає», довше лишається в нахилі.",
	"wt_level_gain": "Як м'яко крила підходять до горизонту, коли відпустив. Більше: вирівнюється рішуче й точно. Менше: плавно «доповзає», довше лишається в нахилі.",
	"level_rate_deg": "Найбільша швидкість вирівнювання крил, коли відпустив. Більше: рівно швидше. Менше: вирівнювання повільне й спокійне.",
	"wt_level_rate_deg": "Найбільша швидкість вирівнювання крил, коли відпустив. Більше: рівно швидше (зараз 2,5–3 с). Менше: вирівнювання повільне й спокійне.",
	"mass": "Маса літака. Більше: повільніше розганяється, але й довше тримає швидкість. Менше: легкий і моторний, але швидко гальмує.",
	"inertia": "Інерція крену й носа. Більше: літак рушає й зупиняється «важко», із запізненням. Менше: відгукується миттєво, легкий.",
	"response": "Загальна гострота керування (множник усіх «жорсткостей»). Більше: гостро й швидко, може смикатися. Менше: м'яко, з помітним запізненням.",
	"thrust": "Тяга мотора: розгін і набір висоти. Більше: швидко розганяється, петля й набір даються легко. Менше: літак млявий, на петлі втрачає швидкість.",
	"top_speed": "Найбільша швидкість у горизонтальному польоті. Більше: літак швидший. Менше: повільніший, усе відбувається спокійніше.",
	"cam_distance": "Відстань камери від літака. Більше: літак менший, більше видно навколо. Менше: літак великий, видно менше.",
	"cam_height_deg": "Наскільки камера вище літака. Більше: дивишся згори, краще видно землю. Менше (мінус): камера нижче, більше неба.",
	"plane_screen_y": "Де літак по висоті екрана. Більше: літак нижче, перед прицілом більше простору. Менше: літак ближче до центру й прицілу.",
	"follow": "Як тісно камера йде за носом. Більше: камера жорстко прив'язана, реагує одразу. Менше: камера плавно «пливе» й відстає на маневрах.",
	"roll_follow": "Чи нахиляється горизонт разом із літаком. Більше: камера крениться з літаком. 0: горизонт рівний. Обмежено найбільшим нахилом горизонту (зараз 0°).",
	"view_down_deg": "Наскільки камера дивиться вниз разом із носом у піке. 90: повністю, видно лише землю. Менше: камера зупиняється, смуга горизонту лишається.",
	"view_up_deg": "Наскільки камера дивиться вгору разом із носом у наборі. 90: повністю, видно лише небо. Менше: камера зупиняється, горизонт лишається.",
	"stick_size": "Розмір кола джойстика. Відхилення рахується від кола, тож більше коло = довший рух пальця й точніше керування. Менше: коротший рух, швидше.",
	"dead_zone": "Скільки руху біля центру ігнорується. Більше: тремтіння пальця не заважає, але дрібні поправки зникають. Менше: літак ловить найменший рух.",
	"curve": "Як сила керування росте від відхилення. Більше: малі рухи м'які, легше цілитися, різко лише на краю. Менше (до 1): рівномірно, малий рух уже помітний.",
	"stick_full": "На якій частці радіуса вже повне відхилення (0,9 = біля краю). Рахується від розміру кола. Більше: на повну — лише біля краю. Менше: повне коротким рухом.",
	"wt_bank_side_deg": "WT: нахил, коли джойстик рівно вбік. Більше (до 90): рівний поворот на ребрі. Менше: нахил менший, і поворот іде з набором висоти.",
	"wt_bank_low_deg": "WT: нахил, коли джойстик вниз-вбік. Більше: майже догори животом, крута спіраль униз. Менше: ближче до звичайного повороту з легким зниженням.",
	"wt_push_rate_deg": "WT: джойстик униз — як швидко опускається ніс. Більше: ніс падає швидко. Менше: плавно переходиш у зниження.",
	"wt_dive_max_deg": "WT: найкрутіше піке від джойстика вниз і вниз-вбік. Більше: майже прямовисне піке й крута спіраль. Менше: пологіше, безпечніше біля землі.",
	"wt_align_deg": "WT: коли літак починає тягнути під час крену. Більше: тягне одразу, ще кренячись (швидше, але неточно). Менше: спершу докрениться, потім тягне.",
	"wt_release_rate_deg": "WT: відпустив — як швидко ніс повертається до горизонту. Більше: різкий вихід із піке чи набору. Менше: м'який, довгий вихід.",
	"bank_max_deg": "Класичний: нахил на повному відхиленні вбік. Більше: крутіший нахил і тугіший поворот. Менше: пологий нахил, ширші повороти.",
	"turn_shape": "Класичний: як поворот залежить від нахилу. Більше: малий нахил ледь повертає, повертає лише великий. Менше: навіть малий нахил помітно повертає.",
	"climb_deg": "Класичний: кут набору на повному вгору. Більше: крутий набір, швидше гальмуєш. Менше: пологий набір.",
	"dive_deg": "Класичний: кут піке на повному вниз. Більше: круте піке, швидкий розгін. Менше: пологе зниження.",
	"path_gain": "Класичний: як твердо ніс виходить на потрібний кут. Більше: швидко й точно. Менше: м'яко, з запізненням, ніс «доїжджає».",
	"release_gain": "Відпустив: як швидко згасає набір чи зниження (діє й у WT). Більше: ніс швидко стає до горизонту. Менше: літак ще довго йде вгору чи вниз.",
	"release_rate_deg": "Класичний: як швидко ніс рухається при малому відхиленні вгору-вниз. Більше: навіть легкий рух швидко веде ніс. Менше: малі рухи м'якші.",
	"sag_deg": "Відпустив у великому нахилі: на скільки опускається ніс (діє й у WT). Більше: помітно «клює» вниз. Менше: 0 — ніс не опускається.",
}

var game: Node
var scenic := false

var flying := false # free flight is on (button + data box)
var open := false # the panel itself
var paused := false
## «Зберегти як мій пресет» also rewrites res://config/flight_tuning.cfg
## when run from the project (the editor build); tests switch it off.
var write_res := OS.has_feature("editor")
var targets := false
var font: Font
var s := 1.0
var scroll := 0.0
var toast := ""
var toast_t := 0.0
var _rows: Array = [] # [rect, kind, data]: kind "group" / "mode" / "row"
var _content_h := 0.0
var _btn := {} # name -> Rect2
var _touch := -1 # the finger working the panel
var _drag_row := -1
var _drag_scroll := false
var _drag_y := 0.0
var _press_p := Vector2.ZERO


func compact() -> bool:
	return flying and scenic and not open and not targets and not paused


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	font = UI.base_font()


func _process(delta: float) -> void:
	toast_t = maxf(0.0, toast_t - delta)
	if flying:
		queue_redraw()


## The active var of a row (classic / WT pairs).
static func row_var(r: Variant) -> String:
	if r is Array:
		return r[1] if FlightTuning.wt_mode() else r[0]
	return r


func _vs() -> Vector2:
	return get_viewport_rect().size


func button_rect() -> Rect2:
	var vs := _vs()
	s = clampf(vs.y / 720.0, 0.6, 3.0)
	return Rect2(Vector2(vs.x * 0.5 - 90.0 * s, 86.0 * s), Vector2(180.0 * s, 52.0 * s))


func panel_rect() -> Rect2:
	var vs := _vs()
	s = clampf(vs.y / 720.0, 0.6, 3.0)
	var x0 := vs.x * 0.54
	return Rect2(Vector2(x0, 10.0 * s), Vector2(vs.x - x0 - 10.0 * s, vs.y - 20.0 * s))


## Screen areas the flight controls must leave alone right now.
func blocked() -> Array:
	if not flying or compact():
		return []
	var out: Array = [button_rect()]
	if open:
		out.append(panel_rect())
	return out


func _layout() -> void:
	var pr := panel_rect()
	_rows.clear()
	var x := pr.position.x + 14.0 * s
	var w := pr.size.x - 28.0 * s
	var top := pr.position.y + 74.0 * s
	var y := top - scroll
	_rows.append([Rect2(Vector2(x, y), Vector2(w, 56.0 * s)), "mode", null])
	y += 62.0 * s
	for g in GROUPS:
		_rows.append([Rect2(Vector2(x, y), Vector2(w, 36.0 * s)), "group", g[0]])
		y += 36.0 * s
		for r in g[1]:
			var h := _band_h(row_var(r), w) + _hint_h(row_var(r), w)
			_rows.append([Rect2(Vector2(x, y), Vector2(w, h)), "row", r])
			y += h + 4.0 * s
	_content_h = y + scroll - top
	# header: pause, targets, close; bottom bar: reset, save, my preset, apply
	var hy := pr.position.y + 10.0 * s
	_btn["close"] = Rect2(Vector2(pr.end.x - 64.0 * s, hy), Vector2(54.0 * s, 52.0 * s))
	_btn["targets"] = Rect2(Vector2(_btn["close"].position.x - 196.0 * s, hy), Vector2(186.0 * s, 52.0 * s))
	_btn["pause"] = Rect2(Vector2(_btn["targets"].position.x - 176.0 * s, hy), Vector2(166.0 * s, 52.0 * s))
	var by := pr.end.y - 64.0 * s
	var bw := (pr.size.x - 28.0 * s - 18.0 * s) / 4.0
	var names := ["reset", "save", "load", "apply"]
	for i in names.size():
		_btn[names[i]] = Rect2(Vector2(pr.position.x + 14.0 * s + i * (bw + 6.0 * s), by), Vector2(bw, 54.0 * s))


func _list_clip() -> Vector2:
	var pr := panel_rect()
	return Vector2(pr.position.y + 66.0 * s, pr.end.y - 72.0 * s)


func _t(p: Vector2, txt: String, size: float, col: Color, w: float = -1.0, al: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	UI.text(self, p, txt, size * s, col, al, w)


static func value_text(v: String) -> String:
	var x := FlightTuning.get_value(v)
	if FlightTuning.INTS.has(v):
		return "так" if x >= 0.5 else "ні"
	if v == "roll_follow":
		return "%d%%" % roundi(x * 100.0)
	var p: Array = FlightTuning.param(v)
	if not p.is_empty() and float(p[6]) >= 1.0:
		return "%d" % roundi(x)
	if not p.is_empty() and float(p[6]) >= 0.1:
		return "%.1f" % x
	return "%.2f" % x


func _draw() -> void:
	if not flying or compact():
		return
	var vs := _vs()
	s = clampf(vs.y / 720.0, 0.6, 3.0)
	_draw_data()
	if not open:
		var b := button_rect()
		UI.button(self, b, "ФІЗИКА", s, UI.PRIMARY, 20, "pp_open")
		_draw_toast(Vector2(vs.x * 0.5, b.end.y + 40.0 * s))
		return
	_layout()
	var pr := panel_rect()
	UI.panel(self, pr, s, Color(0.04, 0.06, 0.14, 0.9), UI.BORDER)
	var clip := _list_clip()
	for row in _rows:
		var r: Rect2 = row[0]
		if r.position.y < clip.x or r.end.y > clip.y:
			continue
		match row[1]:
			"group":
				_t(Vector2(r.position.x + 4.0 * s, r.position.y + 26.0 * s), "> " + str(row[2]), 16, UI.MUTED)
			"mode":
				UI.panel(self, r, s, UI.NAVY, UI.BORDER_DIM)
				_t(Vector2(r.position.x + 12.0 * s, r.get_center().y + 7.0 * s), "Керування", 18, UI.TEXT)
				var wt := FlightTuning.wt_mode()
				UI.button(self, _mode_rect(r, 0), "Класичне", s, UI.NORMAL if wt else UI.SELECTED, 16, "pp_m0")
				UI.button(self, _mode_rect(r, 1), "Як у WT", s, UI.SELECTED if wt else UI.NORMAL, 16, "pp_m1")
			"row":
				_draw_row(r, row_var(row[2]))
	# header and bottom bar over the scrolled rows
	draw_rect(Rect2(pr.position + Vector2(2, 2) * s, Vector2(pr.size.x - 4.0 * s, 62.0 * s)), Color(0.04, 0.06, 0.14))
	draw_rect(Rect2(Vector2(pr.position.x + 2.0 * s, pr.end.y - 70.0 * s), Vector2(pr.size.x - 4.0 * s, 68.0 * s)), Color(0.04, 0.06, 0.14))
	_t(Vector2(pr.position.x + 18.0 * s, pr.position.y + 46.0 * s), "ФІЗИКА", 28, UI.TEXT)
	UI.button(self, _btn["pause"], "Пауза: " + ("так" if paused else "ні"), s, UI.SELECTED if paused else UI.NORMAL, 16, "pp_pause")
	UI.button(self, _btn["targets"], "Мішені: " + ("так" if targets else "ні"), s, UI.SELECTED if targets else UI.NORMAL, 16, "pp_targets")
	UI.button(self, _btn["close"], "X", s, UI.NORMAL, 20, "pp_close")
	UI.button(self, _btn["reset"], "Скинути до стандартних", s, UI.NORMAL, 14, "pp_reset")
	UI.button(self, _btn["save"], "Зберегти як мій пресет", s, UI.NORMAL, 14, "pp_save")
	UI.button(self, _btn["load"], "Мій пресет", s, UI.NORMAL if FileAccess.file_exists(FlightTuning.PRESET_PATH) else UI.DISABLED, 14, "pp_load")
	UI.button(self, _btn["apply"], "Застосувати для всієї гри", s, UI.PRIMARY, 14, "pp_apply")
	_draw_toast(Vector2(pr.get_center().x, pr.end.y - 90.0 * s))


func _draw_toast(at: Vector2) -> void:
	if toast_t <= 0.0 or toast == "":
		return
	var w := minf(_vs().x * 0.5, UI.width(toast, UI.px(16.0 * s)) + 40.0 * s)
	var r := Rect2(Vector2(at.x - w * 0.5, at.y - 30.0 * s), Vector2(w, 44.0 * s))
	UI.panel(self, r, s, UI.NAVY_HI, UI.GOLD)
	UI.text_wrap(self, Vector2(r.position.x + 10.0 * s, r.position.y + 28.0 * s), toast, 16.0 * s, UI.TEXT, r.size.x - 20.0 * s, HORIZONTAL_ALIGNMENT_CENTER)


func _mode_rect(r: Rect2, i: int) -> Rect2:
	var bw := r.size.x * 0.28
	return Rect2(Vector2(r.end.x - 8.0 * s - bw * (2 - i), r.position.y + 5.0 * s), Vector2(bw - 4.0 * s, r.size.y - 10.0 * s))


## The top band of a row (name, slider, value); the hint goes under it.
func _band(r: Rect2) -> Rect2:
	var v := ""
	for row in _rows:
		if row[0] == r and row[1] == "row":
			v = row_var(row[2])
	return Rect2(r.position, Vector2(r.size.x, _band_h(v, r.size.x)))


## The band is taller when the name wraps onto two lines.
func _band_h(v: String, w: float) -> float:
	var fs := float(UI.px(16.0 * s))
	var n := UI.wrap_lines(str(NAMES.get(v, v)), fs, w * 0.48).size() if v != "" else 1
	return ROW_H * s + (n - 1) * fs * 1.05


## Hint text: its pixel size, and the height it takes under the band.
func _hint_px() -> float:
	return float(UI.px(HINT_SIZE * s))


func _hint_h(v: String, w: float) -> float:
	var t: String = HINTS.get(v, "")
	if t == "":
		return 0.0
	var n := UI.wrap_lines(t, _hint_px(), w - 24.0 * s).size()
	return n * _hint_px() * 1.05 + 8.0 * s


## Slider track: 52%..84% of the row's top band.
func _track(r: Rect2) -> Rect2:
	var b := _band(r)
	return Rect2(Vector2(b.position.x + b.size.x * 0.52, b.get_center().y - 4.0 * s), Vector2(b.size.x * 0.32, 8.0 * s))


func _draw_row(row: Rect2, v: String) -> void:
	UI.panel(self, row, s, UI.NAVY, UI.BORDER_DIM)
	var p: Array = FlightTuning.param(v)
	if p.is_empty():
		return
	var hint: String = HINTS.get(v, "")
	if hint != "":
		var fs := _hint_px()
		UI.text_wrap(self, Vector2(row.position.x + 12.0 * s, row.position.y + _band_h(v, row.size.x) + fs * 0.55), hint, fs / UI.SCALE, UI.MUTED, row.size.x - 24.0 * s, HORIZONTAL_ALIGNMENT_LEFT, 8, 1)
	var r := Rect2(row.position, Vector2(row.size.x, _band_h(v, row.size.x)))
	UI.text_wrap(self, Vector2(r.position.x + 12.0 * s, r.get_center().y + 6.0 * s), str(NAMES.get(v, v)), 16.0 * s, UI.TEXT, r.size.x * 0.48)
	var val := FlightTuning.get_value(v)
	if FlightTuning.INTS.has(v):
		var on := val >= 0.5
		var tg := Rect2(Vector2(r.end.x - 76.0 * s, r.get_center().y - 13.0 * s), Vector2(56.0 * s, 26.0 * s))
		UI.panel(self, tg, s, UI.ORANGE if on else Color(0.12, 0.14, 0.22), UI.ORANGE_HI if on else UI.BORDER_DIM)
		var kx := tg.end.x - 24.0 * s if on else tg.position.x + 4.0 * s
		draw_rect(Rect2(Vector2(kx, tg.position.y + 4.0 * s).round(), Vector2(20.0 * s, 18.0 * s).round()), Color.WHITE)
		return
	var fr := clampf((val - float(p[4])) / (float(p[5]) - float(p[4])), 0.0, 1.0)
	var t := _track(row)
	t = Rect2(t.position.round(), t.size.round())
	draw_rect(t, Color(0, 0, 0, 0.5))
	# the standard value: a small tick on the track
	var dv := float(FlightTuning.defaults.get(v, val))
	var dx := roundf(t.position.x + t.size.x * clampf((dv - float(p[4])) / (float(p[5]) - float(p[4])), 0.0, 1.0))
	draw_rect(Rect2(Vector2(dx - 1.0 * s, t.position.y - 6.0 * s), Vector2(2.0 * s, t.size.y + 12.0 * s)), Color(1, 1, 1, 0.35))
	draw_rect(Rect2(t.position, Vector2(roundf(t.size.x * fr), t.size.y)), UI.BLUE if absf(val - dv) < 1e-4 else UI.ORANGE)
	var kn := Rect2(Vector2(roundf(t.position.x + t.size.x * fr - 7.0 * s), r.get_center().y - 12.0 * s), Vector2(14.0 * s, 24.0 * s))
	UI.panel(self, kn, s, UI.WHITE_FILL, Color.WHITE)
	_t(Vector2(r.end.x - 96.0 * s, r.get_center().y + 7.0 * s), value_text(v), 18, UI.TEXT, 86.0 * s, HORIZONTAL_ALIGNMENT_RIGHT)


## The live data box (top left): what the plane is doing right now.
func _draw_data() -> void:
	var j: Jet = game.jet if game != null else null
	if j == null:
		return
	var r := Rect2(Vector2(196.0 * s, 96.0 * s), Vector2(270.0 * s, 184.0 * s))
	UI.panel(self, r, s, Color(0.03, 0.05, 0.12, 0.7), UI.BORDER_DIM)
	var gy := 0.0
	if Jet.ground != null:
		gy = Jet.ground.height(j.position.x, j.position.z)
	var lines := [
		"Швидкість  %d км/год" % roundi(j.speed * 3.6),
		"Висота     %d м" % roundi(j.position.y),
		"Над землею %d м" % roundi(j.position.y - gy),
		"Крен       %+d°" % roundi(rad_to_deg(j.bank_angle())),
		"Перевант.  %.1f G" % j.g_load,
		"Поворот    %.1f °/с" % absf(rad_to_deg(j.turn_rate)),
	]
	for i in lines.size():
		UI.text(self, Vector2(r.position.x + 12.0 * s, r.position.y + 28.0 * s + i * 27.0 * s), lines[i], 15.0 * s, UI.TEXT, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 20.0 * s)


func say(t: String) -> void:
	toast = t
	toast_t = 3.5


# ------------------------------------------------------------------ input

func set_var(v: String, x: float) -> void:
	var p: Array = FlightTuning.param(v)
	if p.is_empty():
		return
	x = clampf(snappedf(x, float(p[6])), float(p[4]), float(p[5]))
	FlightTuning.set_value(v, x)
	changed.emit(v)


func _slider_at(i: int, px: float) -> void:
	var r: Rect2 = _rows[i][0]
	var v := row_var(_rows[i][2])
	var p: Array = FlightTuning.param(v)
	var t := _track(r)
	set_var(v, lerpf(float(p[4]), float(p[5]), clampf((px - t.position.x) / t.size.x, 0.0, 1.0)))


func _row_at(p: Vector2) -> int:
	var clip := _list_clip()
	if p.y < clip.x or p.y > clip.y:
		return -1
	for i in _rows.size():
		if _rows[i][1] != "group" and _rows[i][0].has_point(p):
			return i
	return -1


func press(key: String) -> void:
	UI.press("pp_" + key)
	match key:
		"open":
			open = true
			scroll = 0.0
		"close":
			open = false
		"pause":
			paused = not paused
			pause_toggled.emit(paused)
		"targets":
			targets = not targets
			targets_toggled.emit(targets)
		"reset":
			FlightTuning.set_values(FlightTuning.defaults)
			changed.emit("")
			say("Стандартні числа повернуто")
		"save":
			var ok := FlightTuning.save_to(FlightTuning.PRESET_PATH)
			DisplayServer.clipboard_set(FlightTuning.to_text())
			if write_res:
				FlightTuning.save_to(ProjectSettings.globalize_path(FlightTuning.PATH))
			say("Пресет збережено, числа скопійовано — вставте їх у повідомлення" if ok else "Не вдалося зберегти пресет")
		"load":
			if FlightTuning.load_from(FlightTuning.PRESET_PATH):
				changed.emit("")
				say("Мій пресет завантажено")
			else:
				say("Пресет ще не збережено")
		"apply":
			var ok := FlightTuning.save_to(FlightTuning.USER_PATH)
			applied.emit()
			say("Діє в усій грі (і після перезапуску)" if ok else "Не вдалося зберегти")


func _press_at(p: Vector2) -> bool:
	if compact():
		return false
	if not open:
		if button_rect().has_point(p):
			press("open")
			return true
		return false
	if not panel_rect().has_point(p):
		return false
	_layout()
	_press_p = p
	for k in _btn:
		if _btn[k].has_point(p):
			press(k)
			return true
	var i := _row_at(p)
	if i >= 0 and _rows[i][1] == "row":
		var v := row_var(_rows[i][2])
		if not FlightTuning.INTS.has(v) and p.x > _rows[i][0].position.x + _rows[i][0].size.x * 0.48 and p.y < _band(_rows[i][0]).end.y:
			_drag_row = i
			_slider_at(i, p.x)
			return true
	_drag_scroll = true
	_drag_y = p.y
	return true


func _release_at(p: Vector2) -> void:
	if _drag_scroll and p.distance_to(_press_p) < 12.0 * s:
		var i := _row_at(p)
		if i >= 0:
			if _rows[i][1] == "mode":
				for k in 2:
					if _mode_rect(_rows[i][0], k).has_point(p):
						set_var("steer_mode", k)
			else:
				var v := row_var(_rows[i][2])
				if FlightTuning.INTS.has(v):
					set_var(v, 0.0 if FlightTuning.get_value(v) >= 0.5 else 1.0)
	_drag_row = -1
	_drag_scroll = false


func _move_to(p: Vector2) -> void:
	if _drag_row >= 0:
		_slider_at(_drag_row, p.x)
	elif _drag_scroll:
		var clip := _list_clip()
		scroll = clampf(scroll - (p.y - _drag_y), 0.0, maxf(0.0, _content_h - (clip.y - clip.x) + 8.0 * s))
		_drag_y = p.y


func _input(event: InputEvent) -> void:
	if not flying or not visible:
		return
	if event is InputEventScreenTouch:
		var e := event as InputEventScreenTouch
		if e.pressed:
			if _touch < 0 and _press_at(e.position):
				_touch = e.index
				get_viewport().set_input_as_handled()
		elif e.index == _touch:
			_release_at(e.position)
			_touch = -1
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		if event.index == _touch:
			_move_to(event.position)
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION:
		var mb := event as InputEventMouseButton
		if open and panel_rect().has_point(mb.position) and mb.pressed and (mb.button_index == MOUSE_BUTTON_WHEEL_DOWN or mb.button_index == MOUSE_BUTTON_WHEEL_UP):
			_drag_scroll = true
			_drag_y = 0.0
			_move_to(Vector2(0, -60.0 * s if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN else 60.0 * s))
			_drag_scroll = false
			get_viewport().set_input_as_handled()
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				if _touch < 0 and _press_at(mb.position):
					_touch = 99
					get_viewport().set_input_as_handled()
			elif _touch == 99:
				_release_at(mb.position)
				_touch = -1
				get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _touch == 99 and event.device != InputEvent.DEVICE_ID_EMULATION:
		_move_to(event.position)
		get_viewport().set_input_as_handled()
