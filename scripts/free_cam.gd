class_name FreeCam
extends Control
## Developer tool «Вільна камера»: fly over the map without a plane to look
## at it and take screenshots. Only in debug builds, opened from the hidden
## developer menu (hold the title on the main menu).
##  - no physics, no collisions: the camera passes through mountains
##  - joystick (bottom left) moves level with the ground, a swipe anywhere
##    else looks around, UP / DOWN buttons, a speed slider (5 m/s .. 5 km/s)
##  - corner readout: MAP_SPEC grid x, y (MapGrid), altitude, height above
##    the ground, speed
##  - POINTS: the MAP_SPEC key points (campaign/map_points.json), a tap
##    teleports there (the camera looks at the point from the south)
##  - TIME (day / dawn / dusk / night / overcast) and FOG (normal / off / thick)
##  - the readout shows FPS with the mean and the longest frame of the last
##    second, the firs in view and those hidden behind mountains,
##    triangles, draw calls, the render's height
##  - STYLE: sliders for the colour trims: brightness, saturation,
##    contrast, warmth;
##    the numbers show on each slider, kept in the settings ("art")
##  - HIDE: the interface disappears, a tap brings it back
##  - PHOTO: a clean frame (no interface) saved to the phone's gallery
##    (Pictures/Valdmark), on a desktop to user://screenshots
## Desktop: WASD move, Q / E down / up, drag the mouse to look, wheel = speed.

signal exit_requested

const SPEED_MIN := 5.0
const SPEED_MAX := 5000.0
const TIMES := [["FC_DAY", 0.40], ["FC_DAWN", 0.27], ["FC_DUSK", 0.735], ["FC_NIGHT", 0.02], ["FC_OVERCAST", 0.40]]
const FOGS := ["FC_FOG_ON", "FC_FOG_OFF", "FC_FOG_THICK"]
const THICK_FOG := 3500.0
## The style sliders: settings key, label, range, step shown.
const STYLE := [["bright", "FC_ST_BRIGHT", -0.2, 0.2], ["sat", "FC_ST_SAT", 0.0, 1.6],
	["contrast", "FC_ST_CONTRAST", -0.5, 0.5], ["warm", "FC_ST_WARM", -1.0, 1.0]]
## the layers panel: each part of the scene on or off, the 3D resolution
const LAYERS := [["mountain", "FC_L_MOUNTAIN"], ["trees", "FC_L_TREES"], ["water", "FC_L_WATER"],
	["sky", "FC_L_SKY"], ["shadows", "FC_L_SHADOWS"], ["fog", "FC_L_FOG"]]
const RES3D := [1.0, 0.75, 0.5]
const LOOK_K := 0.0045 # radians per screen pixel (at 720 px tall)

var game: Node
var active := false
var pos := Vector3.ZERO
var yaw := 0.0 # 0 = looking north (-z)
var pitch := -0.3
var speed_k := 0.45 # slider 0..1, log scale
var ui_hidden := false
var points_open := false
var style_open := false
var layers_open := false
var layers := {"mountain": true, "trees": true, "water": true, "sky": true, "shadows": true, "fog": true}
var res3d_i := 0
var _cloud_sh0 := false # the map's own cloud shadows (put back on close)
var time_i := 0
var fog_i := 0
var stick := Vector2.ZERO # -1..1, y + = back
var _up := false
var _down := false
var _keys := Vector3.ZERO
var _fingers := {} # index -> {"role", "start", "last", "t"}
var _capturing := false
var _toast := ""
var _toast_t := 0.0
var _map_fog := 0.0
var s := 1.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false


func open(at: Vector3, p_yaw: float, p_pitch: float) -> void:
	active = true
	_ft.clear()
	_ft_last = 0
	visible = true
	pos = at
	yaw = p_yaw
	pitch = p_pitch
	ui_hidden = false
	points_open = false
	_fingers.clear()
	stick = Vector2.ZERO
	_up = false
	_down = false
	_cloud_sh0 = game.daynight.cloud_shadows
	_map_fog = game.cam.fog_far_override if game.cam.fog_far_override > 0.0 else 15000.0
	_apply_time()


func close() -> void:
	active = false
	visible = false
	_fingers.clear()
	# (the layers back as they were: the switches are for looking only)
	for k: String in layers:
		layers[k] = true
	res3d_i = 0
	layers_open = false
	_apply_layers()


func speed() -> float:
	return SPEED_MIN * pow(SPEED_MAX / SPEED_MIN, speed_k)


func half() -> float:
	return float(game.world_map.half)


func grid() -> Vector2:
	return MapGrid.to_grid(pos.x, pos.z, half())


func ground_y() -> float:
	var mw: MountainWorld = game.mountains
	return mw.height(pos.x, pos.z) if mw != null and mw.visible else 0.0


func basis() -> Basis:
	return Basis.from_euler(Vector3(pitch, yaw, 0.0))


## Frame the harbour and the northern landmarks from their approaches. Other points face north.
func teleport(g: Vector2) -> void:
	var w := MapGrid.to_world(g, half())
	var mw: MountainWorld = game.mountains
	var gy := mw.height(w.x, w.y) if mw != null else 0.0
	pos = Vector3(w.x, gy + 900.0, w.y + 2200.0)
	pos.y = maxf(pos.y, (mw.height(pos.x, pos.z) if mw != null else 0.0) + 150.0)
	yaw = 0.0
	pitch = -atan2(pos.y - gy, 2200.0)
	points_open = false


func _frame_site(at: Vector2, height: float, heading: float, tilt: float) -> void:
	var w := MapGrid.to_world(at, half())
	pos = Vector3(w.x, 0, w.y)
	pos.y = ground_y() + height
	yaw = deg_to_rad(heading)
	pitch = deg_to_rad(tilt)


# ------------------------------------------------------------------ step

## Called by Main every frame instead of the chase camera.
func step(delta: float) -> void:
	if not active:
		return
	_time_frame()
	_toast_t -= delta
	var b := Basis(Vector3.UP, yaw)
	var fwd := -b.z
	var right := b.x
	var mv := stick + Vector2(_keys.x, _keys.z)
	if mv.length() > 1.0:
		mv = mv.normalized()
	var vert := (1.0 if _up else 0.0) - (1.0 if _down else 0.0) + _keys.y
	var v := speed()
	pos += (right * mv.x - fwd * mv.y) * v * delta
	pos.y += clampf(vert, -1.0, 1.0) * v * delta
	pos.y = clampf(pos.y, -500.0, 30000.0)
	var cam: GameCamera = game.cam
	cam.override = null
	cam.cockpit_blend = 0.0
	cam.snap_to(Transform3D(basis(), pos), 60.0)
	cam.focus = pos
	cam.cam_yaw = yaw
	var fog := _map_fog
	if fog_i == 1 or not layers["fog"]:
		fog = 0.0
	elif fog_i == 2:
		fog = THICK_FOG
	RenderingServer.global_shader_parameter_set("fog_far", fog)
	game.daynight.cam_alt = pos.y
	queue_redraw()


func _apply_time() -> void:
	game.daynight.cycle = false
	game.daynight.t = TIMES[time_i][1]
	game.daynight.overcast = 1.0 if TIMES[time_i][0] == "FC_OVERCAST" else 0.0


# ------------------------------------------------------------------ layout

func _vs() -> Vector2:
	return get_viewport_rect().size


func _scale() -> void:
	s = clampf(_vs().y / 720.0, 0.6, 3.0)


func stick_center() -> Vector2:
	return Vector2(170.0 * s, _vs().y - 170.0 * s)


func stick_radius() -> float:
	return 110.0 * s


## Named button rects (screen pixels).
func rects() -> Dictionary:
	_scale()
	var vs := _vs()
	var r := {}
	var bw := 150.0 * s
	var bh := 58.0 * s
	var g := 10.0 * s
	var x := vs.x - 24.0 * s - bw
	var y := 24.0 * s
	for id in ["exit", "photo", "hide", "points"]:
		r[id] = Rect2(x, y, bw, bh)
		x -= bw + g
	x = vs.x - 24.0 * s - bw
	y += bh + g
	r["fog"] = Rect2(vs.x - 24.0 * s - bw * 2.0, y, bw * 2.0, bh)
	r["time"] = Rect2(vs.x - 24.0 * s - bw * 4.0 - g, y, bw * 2.0, bh)
	r["style"] = Rect2(vs.x - 24.0 * s - bw * 4.0 - g, y + bh + g, bw * 2.0, bh)
	r["layers"] = Rect2(vs.x - 24.0 * s - bw * 2.0, y + bh + g, bw * 2.0, bh)
	var ub := 104.0 * s
	r["up"] = Rect2(vs.x - 24.0 * s - ub, vs.y - 2.0 * ub - 44.0 * s, ub, ub)
	r["down"] = Rect2(vs.x - 24.0 * s - ub, vs.y - ub - 24.0 * s, ub, ub)
	r["speed"] = Rect2(vs.x * 0.36, vs.y - 64.0 * s, vs.x * 0.36, 40.0 * s)
	return r


## The style panel: a slider a row, and a reset button under them.
func style_rects() -> Array:
	_scale()
	var vs := _vs()
	# (between the readout and the joystick on the left and the buttons on
	# the right, over the speed slider)
	var w := 440.0 * s
	var h := 30.0 * s
	var g := 22.0 * s
	var x := 320.0 * s
	var y := 290.0 * s
	var out: Array = []
	for k in STYLE.size() + 1:
		out.append(Rect2(x, y + k * (h + g), w if k < STYLE.size() else 240.0 * s, h))
	return out


func _style_set(k: int, p: Vector2) -> void:
	var r: Rect2 = style_rects()[k]
	var d: Array = STYLE[k]
	var f := clampf((p.x - r.position.x) / r.size.x, 0.0, 1.0)
	var v := snappedf(lerpf(d[2], d[3], f), 0.01)
	var art: Dictionary = game.art_style()
	art[d[0]] = v
	Save.settings["art"] = art
	game.apply_art_style()


## The layers panel: a switch a row (LAYERS), then the 3D resolution.
func layer_rects() -> Array:
	_scale()
	var w := 300.0 * s
	var h := 46.0 * s
	var g := 8.0 * s
	# (left of the up/down column)
	var x := _vs().x - 24.0 * s - 104.0 * s - 16.0 * s - w
	var y := 24.0 * s + 3.0 * (58.0 * s + 10.0 * s) + 10.0 * s
	var out: Array = []
	for k in LAYERS.size() + 1:
		out.append(Rect2(x, y + k * (h + g), w, h))
	return out


## The layers as switched: the mountain, the firs, the water, the sky and
## the clouds, the shadows (the relief's, the clouds', the plane's), the
## haze (in step()), the 3D render's resolution.
func _apply_layers() -> void:
	var mw = game.mountains
	if mw != null:
		if mw.painted != null:
			mw.painted.visible = layers["mountain"]
		if mw.forest != null:
			mw.forest.visible = layers["trees"]
		if mw.water != null:
			mw.water.visible = layers["water"]
		if mw.clouds != null:
			mw.clouds.visible = layers["sky"]
		if mw.tmat != null:
			mw.tmat.set_shader_parameter("relief_shadows", layers["shadows"])
	game.env.background_mode = Environment.BG_SKY if layers["sky"] else Environment.BG_COLOR
	game.env.background_color = Color(0.55, 0.62, 0.7)
	game.daynight.cloud_shadows = layers["shadows"] and _cloud_sh0
	var jet_sh: bool = layers["shadows"] and bool(Save.settings.get("jet_shadow", true))
	RenderingServer.global_shader_parameter_set("jet_shadow_size", float(Gfx.SHADOW_SIZE) if jet_sh else 0.0001)
	if game.clouds is Node3D:
		game.clouds.visible = layers["sky"]
	game.pv.set_res_scale(RES3D[res3d_i] if res3d_i > 0 else 0.0)


## The point list: three columns in the middle of the screen.
func point_rects() -> Array:
	_scale()
	var vs := _vs()
	var pts := MapGrid.points()
	var cols := 3
	var rows := (pts.size() + cols - 1) / cols
	var top := 230.0 * s
	var g := 8.0 * s
	var bh := minf(76.0 * s, (vs.y - top - 30.0 * s) / float(rows + 1) - g)
	var bw := minf(360.0 * s, (vs.x - 120.0 * s) / float(cols) - g)
	var left := vs.x * 0.5 - (bw * cols + g * (cols - 1)) * 0.5
	var out: Array = []
	for i in pts.size():
		out.append(Rect2(left + (i / rows) * (bw + g), top + (i % rows) * (bh + g), bw, bh))
	out.append(Rect2(vs.x * 0.5 - 120.0 * s, top + rows * (bh + g) + g, 240.0 * s, bh))
	return out


# ------------------------------------------------------------------ input

func _input(event: InputEvent) -> void:
	if not active:
		return
	if event is InputEventScreenTouch:
		_touch(event.index, event.position, event.pressed)
	elif event is InputEventScreenDrag:
		_drag(event.index, event.position)
	elif event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_touch(-1, event.position, event.pressed)
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			speed_k = clampf(speed_k + 0.03, 0.0, 1.0)
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			speed_k = clampf(speed_k - 0.03, 0.0, 1.0)
	elif event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION:
		if _fingers.has(-1):
			_drag(-1, event.position)
	elif event is InputEventKey and not event.echo:
		var k := (event as InputEventKey).physical_keycode
		var on := 1.0 if event.pressed else 0.0
		match k:
			KEY_W: _keys.z = -on
			KEY_S: _keys.z = on
			KEY_A: _keys.x = -on
			KEY_D: _keys.x = on
			KEY_E: _keys.y = on
			KEY_Q: _keys.y = -on


func _hit_button(p: Vector2) -> String:
	if ui_hidden:
		return ""
	var r := rects()
	for id: String in r:
		if r[id].has_point(p):
			return id
	return ""


func _touch(i: int, p: Vector2, pressed: bool) -> void:
	if not pressed:
		var f: Dictionary = _fingers.get(i, {})
		_fingers.erase(i)
		if str(f.get("role", "")).begins_with("style"):
			Save.store()
		match f.get("role", ""):
			"stick":
				stick = Vector2.ZERO
			"up":
				_up = false
			"down":
				_down = false
			"look":
				# a short tap without a drag brings a hidden interface back
				if ui_hidden and p.distance_to(f["start"]) < 14.0 * s and Time.get_ticks_msec() - int(f["t"]) < 350:
					ui_hidden = false
		return
	var role := "look"
	if style_open and not ui_hidden:
		var sr := style_rects()
		for k in sr.size():
			if (sr[k] as Rect2).grow(10.0 * s).has_point(p):
				if k < STYLE.size():
					_fingers[i] = {"role": "style%d" % k, "start": p, "last": p, "t": Time.get_ticks_msec()}
					_style_set(k, p)
				else:
					Sfx.play("ui")
					Save.settings["art"] = game.ART_DEFAULTS.duplicate()
					game.apply_art_style()
					Save.store()
				return
	if layers_open and not ui_hidden:
		var lr := layer_rects()
		for k in lr.size():
			if (lr[k] as Rect2).has_point(p):
				Sfx.play("ui")
				if k < LAYERS.size():
					var id: String = LAYERS[k][0]
					layers[id] = not layers[id]
				else:
					res3d_i = (res3d_i + 1) % RES3D.size()
				_apply_layers()
				return
	if points_open and not ui_hidden:
		var pr := point_rects()
		var pts := MapGrid.points()
		for k in pr.size():
			if pr[k].has_point(p):
				Sfx.play("ui")
				if k < pts.size():
					teleport(pts[k]["grid"])
					_toast = pts[k]["name"]
					_toast_t = 2.0
				else:
					points_open = false
				return
	var b := _hit_button(p)
	if b != "":
		UI.press("fc_" + b)
		match b:
			"up", "down":
				role = b
				if b == "up":
					_up = true
				else:
					_down = true
			"speed":
				role = "speed"
				_set_speed(p)
			_:
				Sfx.play("ui")
				_button(b)
				return
	elif p.distance_to(stick_center()) < stick_radius() * 1.35:
		role = "stick"
	_fingers[i] = {"role": role, "start": p, "last": p, "t": Time.get_ticks_msec()}
	if role == "stick":
		_set_stick(p)


func _drag(i: int, p: Vector2) -> void:
	if not _fingers.has(i):
		return
	var f: Dictionary = _fingers[i]
	match f["role"]:
		"stick":
			_set_stick(p)
		"speed":
			_set_speed(p)
		var st when st.begins_with("style"):
			_style_set(int(st.substr(5)), p)
		"look":
			var d: Vector2 = p - f["last"]
			yaw -= d.x * LOOK_K / s
			pitch = clampf(pitch - d.y * LOOK_K / s, -1.55, 1.55)
	f["last"] = p


func _set_stick(p: Vector2) -> void:
	stick = ((p - stick_center()) / stick_radius()).limit_length(1.0)


func _set_speed(p: Vector2) -> void:
	var r: Rect2 = rects()["speed"]
	speed_k = clampf((p.x - r.position.x) / r.size.x, 0.0, 1.0)


func _button(b: String) -> void:
	match b:
		"exit":
			exit_requested.emit()
		"photo":
			screenshot()
		"hide":
			ui_hidden = true
			points_open = false
		"points":
			points_open = not points_open
			style_open = false
			layers_open = false
		"style":
			style_open = not style_open
			points_open = false
			layers_open = false
		"layers":
			layers_open = not layers_open
			points_open = false
			style_open = false
		"time":
			time_i = (time_i + 1) % TIMES.size()
			_apply_time()
		"fog":
			fog_i = (fog_i + 1) % FOGS.size()


## Back gesture: closes the point list, else leaves the free camera.
func back() -> void:
	if points_open:
		points_open = false
	elif ui_hidden:
		ui_hidden = false
	else:
		exit_requested.emit()


# ------------------------------------------------------------------ screenshot

func screenshot_dir() -> String:
	if OS.get_name() == "Android":
		return OS.get_system_dir(OS.SYSTEM_DIR_PICTURES).path_join("Valdmark")
	return ProjectSettings.globalize_path("user://screenshots")


## A clean frame: the interface is hidden for one drawn frame.
func screenshot() -> void:
	_capturing = true
	queue_redraw()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	_capturing = false
	var g := grid()
	var name := "valdmark_%s_x%d_y%d.png" % [Time.get_datetime_string_from_system().replace(":", "").replace("-", "").replace("T", "_"), roundi(g.x), roundi(g.y)]
	var dir := screenshot_dir()
	DirAccess.make_dir_recursive_absolute(dir)
	var path := dir.path_join(name)
	var err := img.save_png(path)
	if err != OK:
		# no access to the gallery: keep it in the app's own folder
		dir = ProjectSettings.globalize_path("user://screenshots")
		DirAccess.make_dir_recursive_absolute(dir)
		path = dir.path_join(name)
		err = img.save_png(path)
	_toast = (tr("FC_SAVED") + " " + path) if err == OK else tr("FC_SAVE_FAILED")
	_toast_t = 4.0
	print("free cam screenshot: ", path, " err ", err)


# ------------------------------------------------------------------ draw

func _draw() -> void:
	if not active or _capturing:
		return
	_scale()
	var vs := _vs()
	if _toast_t > 0.0 and _toast != "":
		var a := clampf(_toast_t, 0.0, 1.0)
		UI.text(self, Vector2(0, vs.y * 0.3), _toast, 22 * s, Color(1, 0.95, 0.6, a), HORIZONTAL_ALIGNMENT_CENTER, vs.x, maxi(2, int(3 * s)))
	if ui_hidden:
		return
	# the readout
	var g := grid()
	var gy := ground_y()
	var lines := [
		"X %.1f   Y %.1f" % [g.x, g.y],
		tr("FC_ALT") % roundi(pos.y),
		tr("FC_AGL") % roundi(pos.y - gy),
		tr("FC_SPEED") % roundi(speed()),
	]
	lines.append_array(stats_lines())
	var pr := Rect2(24 * s, 24 * s, 640 * s, (22.0 + 34.0 * lines.size()) * s)
	UI.panel(self, pr, s)
	for k in lines.size():
		UI.text(self, pr.position + Vector2(16 * s, (44.0 + 34.0 * k) * s), lines[k], (24 if k == 0 else 18) * s, UI.GOLD if k == 0 else UI.TEXT)
	var r := rects()
	var labels := {
		"exit": tr("FC_EXIT"), "photo": tr("FC_PHOTO"), "hide": tr("FC_HIDE"), "points": tr("FC_POINTS"),
		"time": tr("FC_TIME") + ": " + tr(TIMES[time_i][0]), "fog": tr("FC_FOG") + ": " + tr(FOGS[fog_i]),
		"style": tr("FC_STYLE"), "layers": tr("FC_LAYERS"),
		"up": tr("FC_UP"), "down": tr("FC_DOWN"),
	}
	for id: String in labels:
		var kind := UI.NORMAL
		if id == "exit":
			kind = UI.PRIMARY
		elif (id == "points" and points_open) or (id == "style" and style_open) or (id == "layers" and layers_open) or (id == "up" and _up) or (id == "down" and _down):
			kind = UI.SELECTED
		UI.button(self, r[id], labels[id], s, kind, 18, "fc_" + id)
	# the speed slider
	var sr: Rect2 = r["speed"]
	UI.panel(self, sr, s)
	draw_rect(Rect2(sr.position, Vector2(sr.size.x * speed_k, sr.size.y)).grow(-3 * s), Color(UI.ORANGE, 0.85))
	UI.text(self, sr.position + Vector2(0, -10 * s), tr("FC_SPEED_SLIDER"), 16 * s, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER, sr.size.x, 2)
	# the joystick
	var c := stick_center()
	draw_arc(c, stick_radius(), 0, TAU, 48, Color(1, 1, 1, 0.55), 3.0 * s)
	draw_circle(c + stick * stick_radius(), 34.0 * s, Color(1, 1, 1, 0.45 if stick == Vector2.ZERO else 0.75))
	if points_open:
		_draw_points()
	if style_open:
		_draw_style()
	if layers_open:
		_draw_layers()


func _draw_layers() -> void:
	var lr := layer_rects()
	var top: Rect2 = lr[0]
	var last: Rect2 = lr[lr.size() - 1]
	UI.panel(self, Rect2(top.position - Vector2(12, 12) * s, Vector2(top.size.x + 24 * s, last.end.y - top.position.y + 24 * s)), s, Color(0.03, 0.05, 0.12, 0.8))
	for k in LAYERS.size():
		var id: String = LAYERS[k][0]
		var on: bool = layers[id]
		UI.button(self, lr[k], tr(LAYERS[k][1]) + ": " + tr("FC_ON" if on else "FC_OFF"), s, UI.SELECTED if on else UI.NORMAL, 16, "fc_l_" + id)
	UI.button(self, last, tr("FC_RES3D") % roundi(RES3D[res3d_i] * 100.0), s, UI.NORMAL, 16, "fc_l_res")


func _draw_style() -> void:
	var sr := style_rects()
	var top: Rect2 = sr[0]
	var last: Rect2 = sr[sr.size() - 1]
	var area := Rect2(top.position.x - 20 * s, top.position.y - 60 * s, top.size.x + 40 * s, last.end.y - top.position.y + 72 * s)
	UI.panel(self, area, s, Color(0.03, 0.05, 0.12, 0.8))
	UI.text(self, Vector2(area.position.x, area.position.y + 26 * s), tr("FC_STYLE"), 20 * s, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER, area.size.x, 2)
	var art: Dictionary = game.art_style()
	for k in STYLE.size():
		var d: Array = STYLE[k]
		var r: Rect2 = sr[k]
		var v := float(art[d[0]])
		var f := inverse_lerp(d[2], d[3], v)
		UI.panel(self, r, s)
		draw_rect(Rect2(r.position, Vector2(r.size.x * f, r.size.y)).grow(-3 * s), Color(UI.ORANGE, 0.85))
		UI.text(self, r.position + Vector2(0, -8 * s), "%s  %.2f" % [tr(d[1]), v], 15 * s, UI.TEXT, HORIZONTAL_ALIGNMENT_LEFT, r.size.x, 2)
	UI.button(self, last, tr("FC_ST_RESET"), s, UI.PRIMARY, 15, "fc_st_reset")


## Performance readout: frames a second with the mean and the longest
## frame of the last second (wall clock, so a hitch shows even when the
## count still reads 60); firs in the camera's view and firs in range but
## hidden behind mountains; triangles and draw calls of the last frame; the
## render's pixel height.
func stats_lines() -> Array:
	var trees := 0
	var hidden := 0
	if game.mountains != null and game.mountains.forest != null:
		trees = game.mountains.forest.shown()
		hidden = game.mountains.forest.hidden_n
	var tris := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	var dc := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var sum := 0.0
	var worst := 0.0
	for f: Array in _ft:
		sum += f[1]
		worst = maxf(worst, f[1])
	var mean := sum / _ft.size() if not _ft.is_empty() else 0.0
	return [tr("FC_STATS") % [Engine.get_frames_per_second(), mean, worst],
		tr("FC_STATS2") % [trees, hidden, tris / 1000, dc, game.pv.res.y]]


var _ft: Array = [] # [ticks usec, frame ms] over the last second
var _ft_last := 0


func _time_frame() -> void:
	var now := Time.get_ticks_usec()
	if _ft_last > 0:
		_ft.append([now, (now - _ft_last) / 1000.0])
	_ft_last = now
	while not _ft.is_empty() and _ft[0][0] < now - 1000000:
		_ft.pop_front()


func _draw_points() -> void:
	var vs := _vs()
	var pr := point_rects()
	var top: Rect2 = pr[0]
	var w: float = pr[pts_count() - 1].end.x - top.position.x
	var area := Rect2(top.position.x - 22 * s, top.position.y - 64 * s, w + 44 * s, pr[pr.size() - 1].end.y - top.position.y + 78 * s)
	UI.panel(self, area, s, Color(0.03, 0.05, 0.12, 0.94))
	UI.text(self, Vector2(area.position.x, area.position.y + 42 * s), tr("FC_POINTS"), 26 * s, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER, area.size.x, 2)
	var pts := MapGrid.points()
	for k in pr.size():
		if k < pts.size():
			var p: Dictionary = pts[k]
			UI.button(self, pr[k], "%d. %s  (%s, %s)" % [p["num"], p["name"], _n(p["grid"].x), _n(p["grid"].y)], s, UI.NORMAL, 15, "fc_pt_%d" % k)
		else:
			UI.button(self, pr[k], tr("FC_CLOSE"), s, UI.PRIMARY, 18, "fc_pt_close")


func pts_count() -> int:
	return MapGrid.points().size()


func _n(v: float) -> String:
	return str(int(v)) if is_equal_approx(v, roundf(v)) else "%.1f" % v
