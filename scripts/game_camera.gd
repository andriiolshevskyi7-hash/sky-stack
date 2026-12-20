class_name GameCamera
extends Camera3D
## Perspective camera with two views that blend smoothly (no cuts):
##  CHASE    - behind and a little above the plane, the plane about a fifth
##             of the screen wide; the camera rides with the plane (no lag
##             that grows with speed), swings in behind it through turns,
##             looks a little ahead of it, keeps the horizon steady (tilts
##             only a little with the bank) and never goes into the plane or
##             the ground. Numbers: config/flight_tuning.cfg [camera].
##  COCKPIT  - first person from the canopy; horizon tilts with the jet's roll
## The camera eases towards the target transform of the current mode, so
## switching modes swoops the camera between viewpoints.

## OVERHEAD (the old top-down view) is gone; the value stays so saved view
## numbers keep their meaning, and it is shown as CHASE.
enum Mode { OVERHEAD, CHASE, COCKPIT }
const MODE_NAMES := ["OVERHEAD", "CHASE", "COCKPIT"]
const FOV := [48.0, 62.0, 76.0]
const FOG_FAR := [0.0, 7000.0, 7000.0]

var mode := Mode.CHASE
var view_h := 336.0 # unused in perspective, kept for API compatibility
var cam_yaw := 0.0 # yaw used for screen-relative steering
var focus := Vector3.ZERO
var shake := 0.0
var cockpit_blend := 0.0 # 0..1, how far the camera is "inside" the cockpit
const COCKPIT_IN := 0.4 # metres from the pilot's eye: the cockpit fully shown
const COCKPIT_OUT := 4.0 # ... and gone
var fog_enabled := true
var _rng := RandomNumberGenerator.new()
var _first := true
var _pos := Vector3.ZERO
var _rot := Quaternion.IDENTITY
var _fov := 62.0
var _fog := 0.0
## Map override of the haze distance (0 = the mode's default).
var fog_far_override := 0.0
var _since_switch := 10.0
## when set, the camera frames this node in a close-up (ejection)
var override: Node3D
## close-up framing for the override (cinematics): camera offset and the
## point it looks at, both relative to the override node
var override_offset := Vector3(26.0, 10.0, 26.0)
var override_look := Vector3(0, 4, 0)
## chase rig state: smoothed flight direction, camera up, last side vector
var _fs := Vector3.ZERO
var _up := Vector3.UP
var _side := Vector3.RIGHT
var _free := 0.0 # 1 = the view follows a loop freely (no dive / climb limit)
var transition := 1.4 # seconds for a view change
var shake_mult := 1.0
## Cockpit head look (x = yaw, + = left; y = pitch, + = up), radians:
## look_target comes from the controls, look follows it smoothly.
var look := Vector2.ZERO
var look_target := Vector2.ZERO
var _orbit_focus := 0.0
const LOOK_MAX := Vector2(2.0, 1.2) # ~115 deg to the side: the seat blocks the view further back
const LOOK_MIN_PITCH := -0.45
## Chase free look: how far round the plane (rad), how quickly the view
## follows the finger, and how gently it comes back behind the tail.
const CHASE_LOOK_MAX := 3.05
const LOOK_FOLLOW := 10.0
const LOOK_RETURN := 4.0
const LOOK_MAX_RATE := 3.0 # rad/s
## The cockpit alive (a wooden camera read as a fixed picture): the pilot's
## head, moving the whole view (cockpit and world alike), and the airframe's
## rattle, the cockpit alone trembling against the eye. Both 0 outside it.
var head_basis := Basis.IDENTITY
var rattle_basis := Basis.IDENTITY
var _hr := Vector3.ZERO # the head's lag: pitch, yaw, roll (rad)
var _hv := Vector3.ZERO
var _vt := 0.0
var _shots := -1
var _kick := 0.0
## head: nod per g over 1 (rad), lean per rad/s of roll, the spring's
## stiffness and damping (a little overshoot: it sways back)
const HEAD_G := 0.009
const HEAD_ROLL := 0.045
const HEAD_K := 55.0
const HEAD_DAMP := 8.0
## turbulence (rad): calm air at low speed .. fast; more under 300 m
const TURB_LO := 0.0025
const TURB_HI := 0.0065
## the airframe's rattle (rad): idle .. full throttle, the afterburner on top
const RATTLE_IDLE := 0.0010
const RATTLE_FULL := 0.0030
const RATTLE_AB := 0.0020


func _ready() -> void:
	projection = PROJECTION_PERSPECTIVE
	# Depth precision ~ distance^2 / (near * 2^24): near 4 instead of 0.5 gives
	# 8x finer depth everywhere. Nothing visible is ever closer than ~5 units
	# (the cockpit draws itself with its own near plane; the chase camera
	# sits tens of metres back). The far
	# plane hardly affects precision (factor far/(far-near) ~ 1); it stays past
	# the 7 km fog so the horizon never shows a cut edge.
	near = 4.0
	far = 30000.0
	fov = 62.0
	current = true


## VIEW button: chase <-> cockpit.
func cycle_mode() -> void:
	mode = Mode.CHASE if mode == Mode.COCKPIT else Mode.COCKPIT
	_since_switch = 0.0


func add_shake(amount: float) -> void:
	shake = minf(shake + amount * shake_mult, 8.0)


## Ground-plane right / up vectors of the screen (for screen-relative steering).
func screen_right() -> Vector3:
	return Vector3(cos(cam_yaw), 0.0, -sin(cam_yaw))


func screen_up() -> Vector3:
	return Vector3(-sin(cam_yaw), 0.0, -cos(cam_yaw))


func _target(m: int, jet: Node3D) -> Transform3D:
	var jp: Vector3 = jet.position
	match m:
		Mode.CHASE, Mode.OVERHEAD:
			return _chase(0.0, jet)
		_:
			var b: Basis = jet.visual_basis()
			var eye := jp + b * PlaneModel.local(Vector3(0.0, 1.49, -1.63))
			return Transform3D(b * Basis(Vector3.UP, look.x) * Basis(Vector3.RIGHT, look.y), eye)


## Distance that makes the plane's wingspan `screen_fraction` of the
## screen width at the chase field of view.
func chase_distance(jet: Node3D) -> float:
	var span: float = jet.span_units() if jet.has_method("span_units") else PlaneModel.SPAN
	var vs := get_viewport().get_visible_rect().size if is_inside_tree() else Vector2(16, 9)
	var aspect := vs.x / maxf(vs.y, 1.0)
	var th := tan(deg_to_rad(FOV[Mode.CHASE]) * 0.5) * aspect
	return span / maxf(0.05, FlightTuning.screen_fraction * 2.0 * th) * FlightTuning.cam_distance


## The chase camera for this frame (delta 0 = just look, no smoothing step).
func _chase(delta: float, jet: Node3D) -> Transform3D:
	var jp: Vector3 = jet.position
	var f3: Vector3 = jet.forward3()
	var want := f3
	var plane_up: Vector3 = jet.orient.y if "orient" in jet else Vector3.UP
	if _fs == Vector3.ZERO:
		_fs = want
		_up = Vector3.UP
	elif delta > 0.0:
		var k := 1.0 - exp(-delta * FlightTuning.follow)
		if _fs.dot(want) > .9999:
			# Nearly parallel vectors have no stable rotation axis.
			_fs = _fs.lerp(want, k).normalized()
		elif _fs.dot(want) < -0.95:
			# turned right round (respawn, loop exit): swing over the plane's up
			_fs = _fs.rotated(plane_up, PI * k).normalized()
		else:
			_fs = _fs.slerp(want, k).normalized()
		# up: mostly the sky's, a little of the plane's bank; the plane's own
		# up takes over going vertical (loops) so the view rolls through
		var vert := smoothstep(0.55, 0.9, absf(_fs.y)) * maxf(_free, _pitch_locked())
		var kr := maxf(FlightTuning.roll_follow, vert)
		var up_t := Vector3.UP * (1.0 - kr) + plane_up * kr
		if up_t.length_squared() < 1e-4:
			up_t = plane_up
		_up = _up.lerp(up_t.normalized(), 1.0 - exp(-delta * FlightTuning.up_follow)).normalized()
	# the view's own direction: the flight direction, but in a dive (or a
	# climb) it looks no steeper than view_down / view_up, so a strip of
	# the horizon stays on screen; loops (the LOOP button) roll freely
	var free_k := 1.0 if (jet.has_method("in_maneuver") and jet.in_maneuver()) else 0.0
	_free = move_toward(_free, free_k, delta * 2.0) if delta > 0.0 else free_k
	var vf := _fs
	var fl := Vector3(_fs.x, 0.0, _fs.z)
	if fl.length_squared() > 1e-4 and _free < 1.0 and _pitch_locked() < 1.0:
		var pc := clampf(asin(clampf(_fs.y, -1.0, 1.0)), -deg_to_rad(FlightTuning.view_down_deg), deg_to_rad(FlightTuning.view_up_deg))
		var limited := fl.normalized() * cos(pc) + Vector3.UP * sin(pc)
		vf = _fs.lerp(limited, 1.0 - _free).normalized() if _fs.dot(limited) > .9999 else _fs.slerp(limited, 1.0 - _free).normalized()
	var side := vf.cross(_up)
	if side.length_squared() > 1e-6:
		_side = side.normalized()
	var up_o := _side.cross(vf).normalized()
	# the horizon tilts at most roll_max_deg (more while going vertical)
	var lvl := Vector3.UP - vf * vf.dot(Vector3.UP)
	if lvl.length_squared() > 1e-4:
		lvl = lvl.normalized()
		var ang := lvl.signed_angle_to(up_o, vf)
		var lim := lerpf(deg_to_rad(FlightTuning.roll_max_deg), PI, smoothstep(0.55, 0.9, absf(vf.y)))
		if absf(ang) > lim:
			up_o = lvl.rotated(vf, signf(ang) * lim)
	var d := chase_distance(jet)
	# behind and above, looking along the view direction: the plane sits at
	# plane_screen_y of the screen height
	var el := atan(2.0 * (FlightTuning.plane_screen_y - 0.5) * tan(deg_to_rad(FOV[Mode.CHASE]) * 0.5))
	var hh := deg_to_rad(FlightTuning.cam_height_deg)
	# the screen centre is the guns' convergence point (Combat.CONVERGE
	# ahead along the view direction, i.e. the nose in steady flight): the
	# camera rises by e so the plane still sits el under that line
	var e := el
	for _i in 4:
		e = el + atan(d * sin(e) / (d * cos(e) + Combat.CONVERGE))
	var p := jp - vf * d * cos(e + hh) + up_o * d * sin(e + hh)
	# (height_deg raises the camera further: the plane sits lower, seen
	# more from above, and the centre stays on the convergence point)
	var t := p + (jp + vf * Combat.CONVERGE - p).normalized() * 4000.0
	# Orbit the sightline and eye together. Ease the aircraft into the
	# centre independently, so a fast swipe cannot jerk it across the HD view.
	if delta > 0.0:
		_orbit_focus = move_toward(_orbit_focus, smoothstep(0.0, 0.6, look.length()), minf(2.8 * delta, 0.045))
	if look != Vector2.ZERO or _orbit_focus > 0.0:
		var orbit := Basis(up_o, look.x)
		var right := (orbit * (p - jp)).cross(up_o).normalized()
		if right.length_squared() > 0.5:
			orbit = Basis(right, clampf(-look.y, -0.9, 1.1)) * orbit
		var forward := orbit * (t - p).normalized()
		p = jp + orbit * (p - jp)
		t = p + forward.slerp((jp - p).normalized(), _orbit_focus) * 4000.0
	# never under the ground (or the sea)
	var gy := 0.0
	if Jet.ground != null:
		gy = Jet.ground.height(p.x, p.z)
	p.y = maxf(p.y, gy + FlightTuning.ground_clearance)
	return Transform3D(Basis.IDENTITY, p).looking_at(t, up_o)


## 1 = the view pitches with the nose all the way (view_down / view_up at
## 85 deg or more): a dive looks down, a climb looks up.
func _pitch_locked() -> float:
	return 1.0 if FlightTuning.view_down_deg >= 85.0 and FlightTuning.view_up_deg >= 85.0 else 0.0


## Put the camera right behind the plane at once (mission start, respawn):
## no easing in from wherever it was.
func snap_behind(jet: Node3D) -> void:
	focus = jet.position
	_orbit_focus = smoothstep(0.0, 0.6, look.length())
	_fs = Vector3.ZERO
	_first = false
	_since_switch = transition
	var t := _chase(0.0, jet) if mode != Mode.COCKPIT else _target(mode, jet)
	snap_to(t, FOV[mode])


## A fixed shot (the title scene) or a snap: pose, field of view.
func snap_to(xf: Transform3D, p_fov: float) -> void:
	_pos = xf.origin
	_rot = xf.basis.get_rotation_quaternion()
	_fov = p_fov
	global_transform = xf
	fov = p_fov
	RenderingServer.global_shader_parameter_set("cam_pos", xf.origin)


func update_cam(delta: float, jet: Node3D, speed_ratio: float) -> void:
	_since_switch += delta
	if mode == Mode.OVERHEAD:
		mode = Mode.CHASE
	if override != null:
		look_target = Vector2.ZERO
	var lt := Vector2(clampf(look_target.x, -LOOK_MAX.x, LOOK_MAX.x), clampf(look_target.y, LOOK_MIN_PITCH, LOOK_MAX.y))
	if mode == Mode.CHASE:
		# round the plane up to (nearly) straight back, never wrapped: a
		# wrap at 180 deg flung the view round the plane the other way each
		# time the finger wobbled across it
		lt = Vector2(clampf(look_target.x, -CHASE_LOOK_MAX, CHASE_LOOK_MAX), clampf(look_target.y, -0.9, 1.1))
	# the finger on: the view swings after it; let go: back behind the tail
	# more gently
	# (at most LOOK_MAX_RATE: a quick flick of the finger still turns the
	# view round smoothly, never in a jump)
	var step := (lt - look) * (1.0 - exp(-delta * (LOOK_FOLLOW if look_target != Vector2.ZERO else LOOK_RETURN)))
	look += step.limit_length(LOOK_MAX_RATE * delta)
	if look.length() < 0.002 and lt == Vector2.ZERO:
		look = Vector2.ZERO
	if _first or (mode != Mode.COCKPIT and _pos.distance_to(jet.position) > chase_distance(jet) * 4.0):
		_fs = Vector3.ZERO # teleported / first frame: start right behind the plane
	var chase_t := _chase(delta, jet) # the rig runs every frame (ready for a view change)
	var t := chase_t if mode != Mode.COCKPIT else _target(mode, jet)
	if override != null and is_instance_valid(override):
		var op := override.global_position
		t = Transform3D(Basis.IDENTITY, op + override_offset).looking_at(op + override_look, Vector3.UP)
	var t_fov: float = FOV[mode] + 9.0 * speed_ratio
	if override != null:
		t_fov = 55.0
	if _first:
		focus = jet.position
		_first = false
		_pos = t.origin
		_rot = t.basis.get_rotation_quaternion()
		_fov = t_fov
	var tk := 1.4 / maxf(0.2, transition)
	var rate_p := 7.0
	var rate_r := 6.0
	if mode == Mode.COCKPIT and override == null:
		# ease in, then lock rigidly to the canopy (a lagging follow would
		# never catch a jet doing ~100 units/s)
		var k := clampf((_since_switch - transition * 0.43) / (transition * 0.57), 0.0, 1.0)
		rate_p = lerpf(4.0, 200.0, k * k)
		rate_r = lerpf(4.0, 200.0, k * k)
	elif _since_switch < transition * 0.85:
		rate_p = minf(rate_p, 3.2 * tk)
		rate_r = minf(rate_r, 3.0 * tk)
	if override == null and mode == Mode.CHASE and _since_switch >= transition and (look != Vector2.ZERO or _orbit_focus > 0.0):
		# Free look already smooths both orbit and focus. Interpolating the
		# eye and rotation separately again would cut across the orbit.
		_pos = t.origin
		_rot = t.basis.get_rotation_quaternion()
	elif override == null and mode != Mode.COCKPIT:
		# chase: the rig is already smooth; ease only in the plane's frame
		# (a view change), so the lag never grows with the speed
		# Previous eye and previous focus share a physics tick. Subtracting
		# the new position here adds a speed-dependent jump during free look.
		var off := (_pos - focus).lerp(t.origin - jet.position, 1.0 - exp(-delta * (rate_p if _since_switch < transition else 60.0)))
		_pos = jet.position + off
		_rot = _rot.slerp(t.basis.get_rotation_quaternion(), 1.0 - exp(-delta * (rate_r if _since_switch < transition else 60.0)))
	else:
		_pos = _pos.lerp(t.origin, 1.0 - exp(-delta * rate_p))
		if mode == Mode.COCKPIT and _since_switch > transition and override == null:
			_pos = t.origin
		_rot = _rot.slerp(t.basis.get_rotation_quaternion(), 1.0 - exp(-delta * rate_r))
	_fov = lerpf(_fov, t_fov, 1.0 - exp(-delta * 3.0))
	var fog_target: float = fog_far_override if fog_far_override > 0.0 else FOG_FAR[mode]
	_fog = lerpf(_fog, fog_target if fog_enabled else 0.0, 1.0 - exp(-delta * 2.0))
	# (inside the cockpit within COCKPIT_IN, gone by COCKPIT_OUT: both well
	# inside the real-size plane, so the chase camera ~20 m behind never
	# sees a ghost of the cockpit over the view)
	cockpit_blend = 0.0 if override != null else clampf(1.0 - (_pos.distance_to(_target(Mode.COCKPIT, jet).origin) - COCKPIT_IN) / (COCKPIT_OUT - COCKPIT_IN), 0.0, 1.0)
	_alive(delta, jet)
	shake = maxf(0.0, shake - delta * 14.0)
	var b := Basis(_rot) * head_basis
	var off := Vector3.ZERO
	if shake > 0.01:
		off = b * Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), 0.0) * shake * 0.6 * (1.0 - cockpit_blend)
	global_transform = Transform3D(b, _pos + off)
	fov = _fov
	focus = jet.position
	# steering frame: follow the camera
	var fwd := -b.z
	cam_yaw = atan2(-fwd.x, -fwd.z)
	RenderingServer.global_shader_parameter_set("cam_pos", global_position)
	RenderingServer.global_shader_parameter_set("fog_far", _fog if _fog > 50.0 else 0.0)


## Smooth noise -1..1 of three sines (incommensurate, no visible period).
func _wave(f: float, ph: float) -> float:
	return sin(_vt * f * TAU + ph) * 0.6 + sin(_vt * f * 2.37 * TAU + ph * 1.7) * 0.3 + sin(_vt * f * 5.1 * TAU + ph * 0.3) * 0.1


## The head and the rattle in the cockpit (head_basis, rattle_basis).
func _alive(delta: float, jet: Node3D) -> void:
	var w := cockpit_blend
	if w <= 0.001 or not (jet is Jet):
		head_basis = Basis.IDENTITY
		rattle_basis = Basis.IDENTITY
		_hr = Vector3.ZERO
		_hv = Vector3.ZERO
		return
	var j: Jet = jet
	_vt += delta
	var sr := clampf(j.speed / 250.0, 0.0, 1.5)
	# the head: nods down under G, lags against the roll, a touch into the turn
	var tgt := Vector3(clampf(-(j.g_load - 1.0) * HEAD_G, -0.06, 0.025),
		clampf(-j.turn_rate * 0.02, -0.03, 0.03),
		clampf(j._roll_rate * HEAD_ROLL, -0.06, 0.06))
	_hv += (tgt - _hr) * HEAD_K * delta
	_hv *= exp(-delta * HEAD_DAMP)
	_hr += _hv * delta
	# turbulence: slow, uneven bumps, faster and low down more
	var agl: float = j.position.y - (Jet.ground.height(j.position.x, j.position.z) if Jet.ground != null else 0.0)
	var turb := lerpf(TURB_LO, TURB_HI, minf(sr, 1.0)) * (1.6 if agl < 300.0 else (0.6 if agl > 1500.0 else 1.0))
	var v := _hr + Vector3(_wave(0.45, 0.0), _wave(0.3, 3.1) * 0.6, _wave(0.55, 5.7) * 1.3) * turb
	# buffet near the stall, the guns' kick, hits
	var buffet := clampf((absf(j.aoa) - 0.2) / 0.12, 0.0, 1.0)
	if j.stalling:
		buffet = 1.0
	if _shots >= 0 and j.shots_fired != _shots:
		_kick = 1.0
	_shots = j.shots_fired
	_kick = maxf(0.0, _kick - delta * 10.0)
	var jolt := 0.005 * buffet + 0.003 * _kick + 0.004 * minf(shake, 3.0)
	v += Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1) * 0.5, _rng.randf_range(-1, 1)) * jolt
	v.x += 0.002 * _kick # (the recoil nods the nose up a hair)
	head_basis = Basis.from_euler(v * w)
	# the rattle: the engine through the airframe, the guns, the buffet
	var eng := lerpf(RATTLE_IDLE, RATTLE_FULL, clampf(j.throttle / Jet.THR_MIL, 0.0, 1.0)) + (RATTLE_AB if j.throttle > Jet.THR_AB else 0.0)
	var r := Vector3(sin(_vt * 71.0) * 0.6 + sin(_vt * 113.0) * 0.4,
		sin(_vt * 83.0 + 1.0) * 0.6 + sin(_vt * 127.0) * 0.4,
		sin(_vt * 97.0 + 2.0) * 0.5) * eng
	r += Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * (0.004 * _kick + 0.004 * buffet)
	rattle_basis = Basis.from_euler(r * w)


## Point on the ground the camera is looking at (for streaming).
func ground_point() -> Vector3:
	var f := -global_transform.basis.z
	var o := global_position
	if f.y < -0.08:
		var t := minf(-o.y / f.y, 1400.0)
		var p := o + f * t
		return Vector3(p.x, 0.0, p.z)
	var p2 := o + Vector3(f.x, 0.0, f.z).normalized() * 900.0
	return Vector3(p2.x, 0.0, p2.z)
