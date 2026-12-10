class_name Controls
extends Node
## Touch controls for a landscape phone. One way to fly (assisted stick,
## Jet._screen_steer):
##  JOYSTICK - bottom left (Settings -> "Joystick left / right" moves it to
##         the right and FIRE / MISSILE / LOOP to the left), always drawn
##         and fixed: the ring never moves. Full deflection is reached a
##         short way out, inside the ring (stick_full); a finger past the
##         ring simply keeps full deflection that way. What the deflection
##         does depends on the steering mode (Jet: classic / WT).
##         ("Invert up / down" swaps up / down). Let go and it levels itself.
##  The other half of the screen - drag = free look (springs back).
##  Right edge THROTTLE lever (stays where left, top = afterburner),
##  FIRE / MISSILE / LOOP icon buttons in an arc, VIEW / PAUSE / INTEL at the
##  top. DOUBLE TAP anywhere off the buttons = release FLARES.
## Keyboard: arrows / WASD (W / up = nose up), T / G throttle, Shift
## afterburner, Space/J fire, M missile, L loop, R flares, C/V view, Esc/P
## pause, I intel, Q / E look left / right, middle mouse drag = look.

signal cam_pressed
signal pause_pressed
signal flares_pressed
signal loop_pressed
signal missile_pressed
signal intel_pressed

var stick := Vector2.ZERO # x: + = bank right, y: + = pull (nose up)
var look := Vector2.ZERO # free look (rad, x + = left, y + = up)
var looking := false
var debug_look := Vector2.INF # tests / screenshots: fixed look
var boost := false # afterburner requested (throttle in the AB zone or Shift)
var fire := false
var throttle := 0.85 # lever position 0..1 (Jet.THR_MIL = military, >= THR_AB = afterburner)
var touch_seen := false
var ui_scale := 1.0
## Pilot style: finger down = nose up.
var invert := false
var enabled := true
var helper_buttons := true
## The joystick on the right (FIRE / MISSILE / LOOP move to the left).
var stick_right := false:
	set(v):
		stick_right = v
		if is_inside_tree():
			_layout()

## Button shapes in screen px. Round buttons store their bounding square.
var btn := {} # name -> Rect2
const ROUND := ["fire", "missile", "loop"]
var throttle_rect := Rect2()
## The joystick: centre and ring radius in screen px. It never moves:
## drag_home = drag_start = its centre, drag_pos the finger while held.
var drag_radius := 92.0
var drag_home := Vector2.ZERO
var drag_start := Vector2.ZERO
var drag_pos := Vector2.ZERO
var dragging := false
const TAP_MS := 220
const DOUBLE_TAP_MS := 330
## A touch this far from the joystick centre (in radii) still takes it.
const GRAB := 2.1
const LOOK_PER_SCREEN := 2.4
var pressed := {} # name -> bool (for drawing)
## Screen rects another panel owns right now (free flight's Physics panel):
## touches starting there are not the flight controls'.
var blocked: Array = []

var _touch_role := {} # index -> role
var _touch_t0 := {} # index -> msec
var _touch_p0 := {}
var _touch_last := {}
var _touch_max := {} # index -> furthest movement (px)
var _drag_index := -1
var _look_index := -1
var _mouse_fire := false
var _mouse_look := false
var _look_drag := Vector2.ZERO
var _last_tap_ms := -10000

# diagnostics
var last_touch := Vector2(-1, -1)
var touch_count := 0
var last_touch_ms := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	touch_seen = DisplayServer.is_touchscreen_available()
	get_viewport().size_changed.connect(_layout)
	_layout()


func _layout() -> void:
	var s := get_viewport().get_visible_rect().size
	ui_scale = clampf(s.y / 720.0, 0.6, 3.0)
	var u := ui_scale
	var m := 22.0 * u
	var tw := 78.0 * u
	throttle_rect = Rect2(Vector2(s.x - m - tw, 132.0 * u), Vector2(tw, s.y - m - 132.0 * u))
	# icon buttons on an arc around the right thumb, left of the throttle
	# (mirrored to the left thumb when the joystick is on the right)
	var c := Vector2(throttle_rect.position.x - 56.0 * u, s.y - m)
	var r := 215.0 * u
	var arc := {"fire": [198.0, 66.0], "missile": [236.0, 52.0], "loop": [270.0, 46.0]}
	btn = {
		"pause": Rect2(Vector2(s.x - m - 64.0 * u, m), Vector2(64.0 * u, 56.0 * u)),
		"view": Rect2(Vector2(s.x - m - 64.0 * u * 2.0 - 14.0 * u, m), Vector2(64.0 * u, 56.0 * u)),
		"intel": Rect2(Vector2(s.x - m - 64.0 * u * 2.0 - 14.0 * u * 2.0 - 120.0 * u, m), Vector2(120.0 * u, 56.0 * u)),
	}
	for n in arc:
		var bc: Vector2 = c + Vector2(cos(deg_to_rad(arc[n][0])), sin(deg_to_rad(arc[n][0]))) * r
		if stick_right:
			bc.x = s.x - bc.x
		btn[n] = _round(bc, float(arc[n][1]) * u)
	# the joystick: a quarter of the screen height across, bottom left (or
	# bottom right, left of the throttle), clear of the screen edges
	drag_radius = FlightTuning.stick_size * s.y * 0.5
	var sx := m + drag_radius + 46.0 * u
	if stick_right:
		sx = throttle_rect.position.x - 24.0 * u - drag_radius
	drag_home = Vector2(sx, s.y - m - drag_radius - 34.0 * u)
	if not dragging:
		drag_start = drag_home
		drag_pos = drag_start


func _round(center: Vector2, radius: float) -> Rect2:
	return Rect2(center - Vector2(radius, radius), Vector2(radius, radius) * 2.0)


## For tests / HUD: centre of a button (or of the throttle lever / joystick).
func button_center(n: String) -> Vector2:
	if n == "throttle":
		return throttle_rect.get_center()
	if n == "stick":
		return drag_home
	return btn[n].get_center()


## Screen point on the throttle lever for a lever value (tests, HUD).
func throttle_point(v: float) -> Vector2:
	var t := throttle_rect
	return Vector2(t.get_center().x, t.end.y - 8.0 * ui_scale - v * (t.size.y - 16.0 * ui_scale))


func reset() -> void:
	_touch_role.clear()
	_drag_index = -1
	_look_index = -1
	dragging = false
	drag_start = drag_home
	drag_pos = drag_start
	stick = Vector2.ZERO
	_look_drag = Vector2.ZERO
	pressed.clear()
	throttle = Jet.THR_MIL


## Joystick deflection, raw (x + = right, y + = finger down), length 0..1,
## measured in the ring's own size (never in pixels or mm): full with the
## finger at stick_full of the radius (0.9 = near the edge), half halfway
## there, whatever the joystick's size; past that still full. A big ring =
## finer control, a small one = quicker.
func deflection() -> Vector2:
	if not dragging:
		return Vector2.ZERO
	return ((drag_pos - drag_start) / (drag_radius * clampf(FlightTuning.stick_full, 0.3, 1.0))).limit_length(1.0)


## Where the knob is drawn (inside the ring), as a fraction of the ring.
func knob_offset() -> Vector2:
	return deflection() * clampf(FlightTuning.stick_full, 0.3, 1.0)


func _hit_button(p: Vector2) -> String:
	for n in btn:
		if not helper_buttons and n == "intel":
			continue
		var r: Rect2 = btn[n]
		if n in ROUND:
			if p.distance_to(r.get_center()) < r.size.x * 0.5 + 6.0 * ui_scale:
				return n
		elif r.grow(6.0 * ui_scale).has_point(p):
			return n
	if throttle_rect.grow(10.0 * ui_scale).has_point(p):
		return "throttle"
	return ""


func _set_throttle_from(p: Vector2) -> void:
	var t := throttle_rect
	throttle = clampf((t.end.y - 8.0 * ui_scale - p.y) / (t.size.y - 16.0 * ui_scale), 0.0, 1.0)


## A quick touch (short, no movement) ended: two of them close together =
## flares.
func _tap() -> void:
	var now := Time.get_ticks_msec()
	if now - _last_tap_ms < DOUBLE_TAP_MS:
		_last_tap_ms = -10000
		if enabled:
			flares_pressed.emit()
	else:
		_last_tap_ms = now


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		touch_seen = true
		var e := event as InputEventScreenTouch
		if e.pressed:
			last_touch = e.position
			touch_count += 1
			last_touch_ms = Time.get_ticks_msec()
			for br: Rect2 in blocked:
				if br.has_point(e.position):
					return
			var b := _hit_button(e.position)
			if b == "pause":
				pause_pressed.emit()
				return
			if b == "intel":
				intel_pressed.emit()
				return
			if not enabled:
				return
			match b:
				"view":
					cam_pressed.emit()
				"loop":
					loop_pressed.emit()
				"missile":
					missile_pressed.emit()
				"throttle":
					_set_throttle_from(e.position)
			_touch_t0[e.index] = Time.get_ticks_msec()
			_touch_p0[e.index] = e.position
			_touch_last[e.index] = e.position
			_touch_max[e.index] = 0.0
			var vw := get_viewport().get_visible_rect().size.x
			var on_stick := e.position.distance_to(drag_home) < drag_radius * GRAB
			if b != "":
				_touch_role[e.index] = b
			elif on_stick and _drag_index < 0:
				_drag_index = e.index
				_touch_role[e.index] = "drag"
				drag_start = drag_home
				drag_pos = e.position
				dragging = true
			elif (e.position.x < vw * 0.5 if stick_right else e.position.x > vw * 0.5) and _look_index < 0:
				_touch_role[e.index] = "look"
				_look_index = e.index
				_look_drag = Vector2.ZERO
			else:
				_touch_role[e.index] = "tap" # elsewhere: only taps count
		else:
			var role: String = _touch_role.get(e.index, "")
			_touch_role.erase(e.index)
			if role in ["drag", "look", "tap"]:
				var dt: int = Time.get_ticks_msec() - int(_touch_t0.get(e.index, 0))
				var moved: float = maxf(float(_touch_max.get(e.index, 0.0)), e.position.distance_to(_touch_p0.get(e.index, e.position)))
				if dt < TAP_MS and moved < 12.0 * ui_scale:
					_tap()
			if e.index == _drag_index:
				_drag_index = -1
				dragging = false
				drag_start = drag_home
				drag_pos = drag_start
			if e.index == _look_index:
				_look_index = -1
				_look_drag = Vector2.ZERO
	elif event is InputEventScreenDrag:
		var e := event as InputEventScreenDrag
		if _touch_p0.has(e.index):
			_touch_max[e.index] = maxf(float(_touch_max.get(e.index, 0.0)), e.position.distance_to(_touch_p0[e.index]))
		var role: String = _touch_role.get(e.index, "")
		if role == "throttle" and enabled:
			_set_throttle_from(e.position)
		elif role == "look":
			_look_drag = e.position - _touch_p0.get(e.index, e.position)
		elif e.index == _drag_index:
			drag_pos = e.position
		_touch_last[e.index] = e.position
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if mm.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if _mouse_look:
			_look_drag += mm.relative
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if mb.button_index == MOUSE_BUTTON_LEFT or mb.button_index == MOUSE_BUTTON_RIGHT:
			_mouse_fire = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_MIDDLE:
			_mouse_look = mb.pressed
			_look_drag = Vector2.ZERO
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			throttle = minf(1.0, throttle + 0.05)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			throttle = maxf(0.0, throttle - 0.05)
	elif event is InputEventKey and event.pressed and not event.echo:
		var k := event as InputEventKey
		match k.physical_keycode:
			KEY_C, KEY_V:
				if enabled:
					cam_pressed.emit()
			KEY_ESCAPE, KEY_P:
				pause_pressed.emit()
			KEY_R:
				if enabled:
					flares_pressed.emit()
			KEY_L:
				if enabled:
					loop_pressed.emit()
			KEY_M:
				if enabled:
					missile_pressed.emit()
			KEY_I:
				intel_pressed.emit()


func _process(delta: float) -> void:
	var k := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		k.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		k.x += 1.0
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		k.y -= 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		k.y += 1.0
	if Input.is_physical_key_pressed(KEY_T):
		throttle = minf(1.0, throttle + 0.6 * delta)
	if Input.is_physical_key_pressed(KEY_G):
		throttle = maxf(0.0, throttle - 0.6 * delta)
	# per-axis dead zone + response curve (config/flight_tuning.cfg): small
	# moves are soft, full deflection is full
	# the curve works on how far the stick is out, not per axis: a full
	# diagonal is full strength both ways (a climbing / diving turn)
	var d := deflection()
	var dm := d.length()
	var raw := (d / dm * FlightTuning.axis(dm) if dm > 0.0 else Vector2.ZERO) if k == Vector2.ZERO else k.limit_length(1.0)
	# finger up = nose up (+y = pull); invert: finger down = nose up
	stick = Vector2(raw.x, raw.y if invert else -raw.y)
	# free look: drag on the right side (or middle mouse); one screen height
	# of drag turns the view ~140 degrees; Q / E look left / right
	var lk := Vector2.ZERO
	var kq := Input.is_physical_key_pressed(KEY_Q)
	var ke := Input.is_physical_key_pressed(KEY_E)
	if kq and ke:
		lk = Vector2(2.0, 0.2)
	elif kq:
		lk = Vector2(1.5, 0.05)
	elif ke:
		lk = Vector2(-1.5, 0.05)
	var look_held := _look_index >= 0 or _mouse_look
	if look_held:
		var hs := get_viewport().get_visible_rect().size.y
		lk = Vector2(-_look_drag.x, -_look_drag.y) / hs * LOOK_PER_SCREEN
	if debug_look != Vector2.INF:
		lk = debug_look
	looking = lk != Vector2.ZERO or look_held
	look = lk
	pressed.clear()
	var held_fire := false
	for i in _touch_role:
		var r: String = _touch_role[i]
		pressed[r] = true
		if r == "fire":
			held_fire = true
	boost = throttle >= AB_ZONE or Input.is_physical_key_pressed(KEY_SHIFT) or Input.is_physical_key_pressed(KEY_K)
	fire = held_fire or _mouse_fire or Input.is_physical_key_pressed(KEY_SPACE) or Input.is_physical_key_pressed(KEY_J)
	if not enabled:
		stick = Vector2.ZERO
		fire = false


const AB_ZONE := 0.92


## Short vibration (hits, lock, stall, crash) if enabled in the settings.
static func haptic(ms: int, strength: float = 0.6) -> void:
	if not bool(Save.settings.get("vibration", true)):
		return
	if OS.has_feature("mobile"):
		Input.vibrate_handheld(ms, strength)
