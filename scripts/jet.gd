class_name Jet
extends Node3D
## Player fighter jet. Cruises above the city; dive down to thread between
## skyscrapers for a score multiplier (hitting one costs hull).
## Flight (all views): stick X turns with a visible bank, stick Y pitches
## (+ = climb). The player's stick comes from the controls (stick scheme) or
## the Instructor (aim scheme). Tricks: loop (LOOP button), front flip (full
## dive + boost held, needs height). Flares (double tap) decoy missiles.

signal hit_building(amount: float)
signal died
signal damaged(amount: float)
signal ejected(pos: Vector3)
signal trick(name: String)

enum { M_NONE, M_LOOP, M_FRONT }

const ALT := CityGen.JET_ALT
const MIN_ALT := 6.0
const MAX_ALT := 1500.0
const MAX_PITCH := 0.62
const MAX_AMMO := 300.0
const RADIUS := 7.0
const FIRE_INTERVAL := 1.0 / 12.0
const BASE_SPEED := 92.0
const BOOST_SPEED := BASE_SPEED * 1.8

## tunables (pause-menu settings)
var cfg := {
	"speed": 130.0, "boost": 1.8, "turn": 1.25, "bank": 52.0, "cruise": 220.0,
	"ceiling": 3000.0, "clearance": 14.0, "crashes": true, "cannon": 300, "reload": 5.0,
	# flight feel (debug sliders): arcade-sim defaults
	"assist": 0.7, # turn assist: +turn / roll rate, smoother stick, lower stall speed
	"g_tol": 8.0, # G at which the grey-out starts
	"bleed": 0.6, # induced drag in turns (1 = full simulator)
}

## --- flight model state (see step): full 3D orientation, speed along the
## nose, throttle, afterburner heat, G load, blackout
const G := 9.8
const MAX_BANK := 1.4 # rad (80 deg)
const THR_MIL := 0.85 # throttle 0..0.85 = idle..military
const THR_AB := 0.92 # above this = afterburner
const AB_HEAT := 13.0 # %/s while burning
const AB_COOL := 9.0
var orient := Basis.IDENTITY
var phys := {}
var throttle := THR_MIL
var in_throttle := THR_MIL # bots
var g_load := 1.0
var gloc := 0.0 # 0..1 blackout
var redout := 0.0
var heat := 0.0
var overheated := false
var stalling := false
var aoa := 0.0
var _n := 1.0
var _roll_rate := 0.0
var _stick_f := Vector2.ZERO
var _ki := 4000.0
var _cd := 0.0001
var _t_mil := 6.0
var _t_ab := 9.0
var _loop_state := 0
var _loop_t0 := 0.0
var _loop_turned := 0.0
var yaw := 0.0
var pitch := 0.0 # + = nose up (can go past 90 deg during loops)
var roll := 0.0 # visual bank, + = left wing down
var roll_extra := 0.0 # extra visual roll (manoeuvres)
var flight_mode := true
var invert_pitch := false
var ammo := MAX_AMMO
var reloading := 0.0
var speed := BASE_SPEED
var turn_rate := 0.0
var health := 100.0
var max_health := 100.0
var boost_energy := 100.0
var boosting := false
var alive := true
var invuln := 0.0
var autopilot := false
## Battle-area boundary: the plane is turned back towards the centre.
var steer_home := false
var man := M_NONE
var man_t := 0.0
var man_dur := 1.0
var man_dir := 1.0
var _pitch0 := 0.0
var _flip_hold := 0.0
var _eject_hold := 0.0

var lowfly_time := 0.0
var lowfly_grace := 0.0
var multiplier := 1
var near_tall := 999.0

var fire_cd := 0.0
var gun_side := 1
var smoke_cd := 0.0
var _t := 0.0

## --- identity / team (player and bots share this class and flight model)
var team := 0
var pilot := "YOU"
var is_player := true
var brain: Object = null # BotBrain for bots
var sheet_name := "jet"
var tint := Color.WHITE
## Aircraft tree: which plane / skin this is and its multipliers.
var plane := -1
var skin := 0
var speed_mult := 1.0
var turn_mult := 1.0
var max_flares := 0
## Was the last hit a missile (for missile / cannon kill stats)?
var last_hit_missile := false
## virtual inputs (bots write these; the player's come from Controls)
var in_stick := Vector2.ZERO
## Bots: in_stick is a DIRECT command (roll rate, G) from the Instructor.
var in_direct := false
var _direct := false # this frame's stick is a direct command
var _ins_side := 1.0 # instructor: side it rolls to for an aim below / behind
var in_boost := false
var in_fire := false
## per-plane combat stats (match results)
var kills := 0
var deaths := 0
var assists := 0
var damage_dealt := 0.0
var shots_fired := 0
var shots_hit := 0
var base_damage := 0.0
var ground_kills := 0
var last_hit_by: Object = null
var hits := {} # attacker Jet -> time of last hit (assists)
var respawn_t := -1.0
var flares_active := 0.0 # > 0: flares out, incoming missiles are decoyed
var flares := 0

var stack: SpriteStack
var controls: Controls
var cam: GameCamera
var chunks: ChunkManager
var combat: Node
var fx: Node
var trails: Trails
var vapor: VaporFX
## Winter map: the mountains under every plane, the propeller-fighter look
## and a higher ceiling (set by the main scene).
static var ground: MountainWorld
static var voxel_style := false
static var ceiling_min := 0.0
var model: VoxelModel
## Debug (--vteam=1): the player flies the other side's plane (screenshots).
static var debug_team := -1
## Debug (--vkind=<type>): the player's voxel plane type (screenshots).
static var debug_kind := ""
var _tip := Vector3(17.0, 3.0, 9.0)
static var _force_vapor := OS.get_cmdline_user_args().has("--vapor")


func _ready() -> void:
	if phys.is_empty():
		set_physics(Planes.physics(0, {}, float(cfg["speed"]) / 130.0))
	stack = SpriteStack.new()
	stack.sheet = sheet_name
	stack.variant = skin
	stack.tint = tint
	add_child(stack)
	vapor = VaporFX.new()
	add_child(vapor)
	vapor.setup(plane)
	_tip = PlaneArt.wingtip(plane)
	position.y = ALT


## Top level speed at military power / with afterburner (HUD, bots, camera).
func base_speed() -> float:
	return float(phys.get("vmil", 150.0))


func boost_speed() -> float:
	return float(phys.get("vab", 200.0))


## Fly plane `p` of the aircraft tree with upgrade levels `lv` and a skin.
func apply_plane(p: int, lv: Dictionary, p_skin: int) -> void:
	plane = p
	skin = p_skin
	var st := Planes.stats(p, lv)
	speed_mult = st["speed_mult"]
	turn_mult = st["turn_mult"]
	max_health = st["hp"]
	health = minf(health, max_health) if health > 0.0 else max_health
	cfg["gun_dmg"] = st["gun"]
	max_flares = st["flares"]
	flares = max_flares
	set_physics(Planes.physics(p, lv, float(cfg["speed"]) / 130.0))
	sheet_name = Planes.sheet_of(p)
	tint = Color.WHITE
	if stack != null:
		stack.set_sheet(sheet_name, p_skin)
		stack.tint = tint
	if vapor != null:
		vapor.setup(p)
	_tip = PlaneArt.wingtip(p)


## Derive the drag polar and thrust from the plane's traits so that the
## plane really tops out at vmil (military) / vab (afterburner) in level
## flight: D/m = cd*V^2 + ki*n^2/V^2,  T_mil/m = tw*g.
func set_physics(ph: Dictionary) -> void:
	phys = ph
	var vs: float = ph["vs"]
	var vmil: float = ph["vmil"]
	var vab: float = ph["vab"]
	_ki = G * float(ph["ind"]) * vs * vs
	_t_mil = float(ph["tw"]) * G
	_cd = maxf(1e-6, (_t_mil - _ki / (vmil * vmil)) / (vmil * vmil))
	_t_ab = _cd * vab * vab + _ki / (vab * vab)


func forward() -> Vector3:
	var f := forward3()
	var h := Vector2(f.x, f.z)
	if h.length() < 0.05:
		return Vector3(-sin(yaw), 0.0, -cos(yaw))
	h = h.normalized()
	return Vector3(h.x, 0.0, h.y)


## Nose / flight-path direction (full 3D).
func forward3() -> Vector3:
	return -orient.z


func right() -> Vector3:
	var f := forward()
	return Vector3(-f.z, 0.0, f.x)


func visual_basis() -> Basis:
	var b := orient
	# angle of attack: the nose rides above the flight path as G builds
	if aoa > 0.001:
		b = b.rotated(b.x, aoa)
	if roll_extra != 0.0:
		b = b.rotated(-b.z, -roll_extra)
	return b


## Point the plane: heading yaw (0 = -Z), flight-path angle, wings level.
func set_attitude(p_yaw: float, p_pitch: float = 0.0) -> void:
	orient = Basis.from_euler(Vector3(p_pitch, p_yaw, 0.0))
	_derive_angles()
	if controls != null and brain == null:
		controls.set_aim(forward3()) # teleported: the aim starts on the nose


func reset(pos: Vector3, p_yaw: float) -> void:
	position = Vector3(pos.x, float(cfg["cruise"]), pos.z)
	set_attitude(p_yaw)
	roll_extra = 0.0
	aoa = 0.0
	man = M_NONE
	ammo = float(cfg["cannon"])
	reloading = 0.0
	speed = base_speed() * 0.9
	throttle = THR_MIL
	g_load = 1.0
	_n = 1.0
	_roll_rate = 0.0
	gloc = 0.0
	redout = 0.0
	heat = 0.0
	overheated = false
	stalling = false
	health = max_health
	flares = max_flares
	boost_energy = 100.0
	alive = true
	visible = true
	invuln = 1.5
	multiplier = 1
	lowfly_time = 0.0
	turn_rate = 0.0
	hits.clear()
	last_hit_by = null
	respawn_t = -1.0
	_loop_state = 0


## Wingspan in game units (the chase camera frames the plane by it).
func span_units() -> float:
	if model != null and VoxelPlane.CFG.has(model.kind):
		return float(VoxelPlane.CFG[model.kind]["wing"]["semi"]) * 2.0 * VoxelPlane.SCALE
	return 44.0


func speed_ratio() -> float:
	return clampf((speed - base_speed()) / maxf(1.0, boost_speed() - base_speed()), 0.0, 1.0)


func in_maneuver() -> bool:
	return man != M_NONE


# ------------------------------------------------------------------ tricks

## Release a salvo of flares (decoys for heat-seeking missiles): limited
## per plane (the flares upgrade adds more). Returns false when none left.
func release_flares() -> bool:
	if not alive or flares <= 0 or flares_active > 0.4:
		return false
	flares -= 1
	flares_active = 1.4
	var f: Node = fx
	if f == null and Missiles.instance != null:
		f = Missiles.instance.fx
	if f != null:
		f.flares(position, -forward3(), forward3() * speed)
	if is_player:
		Sfx.play("flare", -4.0)
	else:
		Sfx.play_at("flare", position, -6.0)
	if Missiles.instance != null:
		Missiles.instance.flare_release(self)
	return true


## Loop: wings level, maximum pull until the nose has come all the way
## round. Real physics: slow down too much at the top and it stalls.
func loop(front: bool = false) -> void:
	if not alive or man == M_LOOP or man == M_FRONT:
		return
	man = M_LOOP
	man_t = 0.0
	man_dur = 12.0
	_loop_turned = 0.0
	if is_player:
		Sfx.play("boost", -6.0, 0.8)
	trick.emit("LOOP")


# ------------------------------------------------------------------ flight

## Tests / scripted moments: forces the stick (Vector2.INF = off).
var stick_override := Vector2.INF


func _stick() -> Vector2:
	_direct = false
	if stick_override != Vector2.INF:
		return stick_override
	if brain != null:
		_direct = in_direct
		return in_stick
	if aim_mode():
		_direct = true
		controls.nose_dir = forward3()
		if steer_home:
			# border: the aim swings back towards the battle area
			var home := Vector3(-position.x, 0.0, -position.z).normalized()
			var af := Vector3(controls.aim_dir.x, 0.0, controls.aim_dir.z)
			if af.length_squared() < 0.01:
				af = Vector3(forward3().x, 0.0, forward3().z)
			var turn := af.normalized().signed_angle_to(home, Vector3.UP)
			if absf(turn) > PI - 0.05:
				turn = -PI * _ins_side # dead behind: the side the instructor turns to
			var aim_h := Basis(Vector3.UP, clampf(turn, -0.03, 0.03)) * controls.aim_dir
			aim_h.y = lerpf(aim_h.y, 0.0, 0.03) # and back towards level
			controls.set_aim(aim_h)
		return Instructor.stick_for(self, controls.aim_dir)
	return controls.stick if controls != null else Vector2.ZERO


## The player flies with the aim scheme (the instructor makes the stick).
func aim_mode() -> bool:
	return brain == null and not autopilot and controls != null and controls.scheme == Controls.AIM and stick_override == Vector2.INF


## yaw / pitch / roll from the orientation (HUD, camera, bots, cockpit).
func _derive_angles() -> void:
	var f := -orient.z
	pitch = asin(clampf(f.y, -1.0, 1.0))
	if Vector2(f.x, f.z).length() > 0.05:
		yaw = atan2(-f.x, -f.z)
	# bank: + = left wing down (same convention as before)
	roll = atan2(orient.x.y, orient.y.y)


## Pilot inputs -> stick (x = bank/turn, y = pull) and throttle.
func _inputs(delta: float) -> Vector2:
	var stick := _stick()
	if autopilot:
		var desired := _autopilot_heading(delta)
		stick.x = clampf(-wrapf(desired - yaw, -PI, PI) * 2.5, -0.8, 0.8) # a banked turn, never a flip
		stick.y = clampf((float(cfg["cruise"]) - position.y) * 0.01 - forward3().y * 2.0, -0.6, 0.6)
	elif brain == null and not aim_mode():
		stick.y *= -1.0 if invert_pitch else 1.0
		if absf(stick.y) < 0.08:
			stick.y = 0.0
	if steer_home and not aim_mode():
		var home := atan2(position.x, position.z) # heading towards the origin
		stick.x = clampf(-wrapf(home - yaw, -PI, PI) * 2.0, -0.94, 0.94) # steep bank, short of a flip
	# flight assist: smooth small corrections (the more assist, the softer)
	var assist := float(cfg.get("assist", 0.7))
	_stick_f = _stick_f.lerp(stick, 1.0 - exp(-delta * lerpf(30.0, 12.0, assist)))
	return _stick_f


func step(delta: float) -> void:
	_t += delta
	if not alive:
		return
	invuln = maxf(0.0, invuln - delta)
	flares_active = maxf(0.0, flares_active - delta)
	var stick := _inputs(delta)
	# ---- throttle + afterburner (heat: overheats, then cools before reuse)
	var thr: float = throttle
	if brain != null:
		thr = in_throttle
	elif controls != null and "throttle" in controls and controls.throttle >= 0.0:
		thr = controls.throttle
	var want_ab := thr >= THR_AB or (in_boost if brain != null else (controls != null and controls.boost))
	if autopilot:
		want_ab = false
		thr = THR_MIL
	if overheated and heat < 40.0:
		overheated = false
	var ab := want_ab and not overheated
	if ab:
		if not boosting and is_player:
			Sfx.play("boost", -4.0)
		heat = minf(100.0, heat + AB_HEAT * delta)
		if heat >= 100.0:
			overheated = true
	else:
		heat = maxf(0.0, heat - AB_COOL * delta)
	boosting = ab
	boost_energy = 100.0 - heat
	var thrust := _t_ab if ab else _t_mil * (0.06 + 0.94 * clampf(minf(thr, THR_MIL) / THR_MIL, 0.0, 1.0))
	# ---- aerodynamics
	var V := maxf(speed, 6.0)
	var f := -orient.z
	var assist := float(cfg.get("assist", 0.7))
	var turn_k := 1.0 + 0.5 * assist # assisted turn rate at the same G
	var vs: float = float(phys.get("vs", 55.0)) * (1.0 - 0.2 * assist)
	var max_g: float = phys.get("max_g", 7.0)
	var agile: float = phys.get("agile", 4.0)
	var n_avail := (V / vs) * (V / vs)
	var soft := clampf((V / vs - 0.7) / 0.6, 0.15, 1.0) # controls go soft near the stall
	var cos_g := sqrt(maxf(0.0, 1.0 - f.y * f.y))
	var bank := atan2(orient.x.y, orient.y.y)
	var roll_cmd := 0.0
	var n_cmd := 1.0
	match man:
		M_LOOP:
			man_t += delta
			# roll wings level relative to the loop plane, then full pull
			roll_cmd = 0.0
			n_cmd = max_g
			if _loop_turned >= TAU * 0.97 or man_t > man_dur:
				man = M_NONE
		_:
			if _direct:
				# instructor (aim scheme, skilled bots): roll rate and G directly,
				# so any attitude is possible (inverted, vertical, over the top)
				roll_cmd = -stick.x
				n_cmd = stick.y * max_g if stick.y >= 0.0 else stick.y * 2.5
			else:
				_stick_roll_pitch(stick, f, bank, cos_g, turn_k, max_g)
				roll_cmd = _sp_roll
				n_cmd = _sp_n
	# roll with inertia
	if man == M_NONE and not _direct:
		# the player's stick (and the autopilot): a tuned top roll rate and a
		# limited roll acceleration, so a roll starts and stops with weight
		var rr_max := deg_to_rad(FlightTuning.roll_rate_deg) * clampf(float(phys.get("roll", 3.0)) / 3.2, 0.7, 1.35) * soft
		var acc := deg_to_rad(FlightTuning.roll_accel_deg) * clampf(agile / 4.0, 0.7, 1.3)
		_roll_rate = move_toward(_roll_rate, roll_cmd * rr_max, acc * delta)
	else:
		var roll_max: float = float(phys.get("roll", 3.0)) * soft * (1.0 + 0.5 * assist)
		_roll_rate = lerpf(_roll_rate, roll_cmd * roll_max, 1.0 - exp(-delta * agile * 1.6))
	orient = orient.rotated(f, -_roll_rate * delta) # positive rate rolls left wing down
	# G with inertia, limited by lift available at this speed and by the airframe
	var n_lim := minf(max_g, n_avail)
	# stall only when really slow AND pulling hard; ease off = quick recovery
	stalling = n_cmd > n_avail and V < vs and n_cmd > 1.2
	if stalling:
		n_lim = n_avail * 0.75 # past the critical angle: lift collapses
		soft = maxf(soft, 0.5)
	n_cmd = clampf(n_cmd, -minf(max_g * 0.45, n_avail * 0.6), n_lim)
	_n = lerpf(_n, n_cmd, 1.0 - exp(-delta * agile * 1.3 * (1.0 if _direct else FlightTuning.g_response)))
	g_load = _n
	# visual angle of attack
	aoa = lerpf(aoa, clampf(_n / maxf(n_avail, 0.2), -0.3, 1.2) * 0.22, 1.0 - exp(-delta * 6.0))
	# forces per unit mass
	var drag := _cd * V * V + _ki * float(cfg.get("bleed", 0.6)) * FlightTuning.turn_bleed * _n * _n / (V * V)
	var up := orient.y
	var grav := Vector3(0, -G, 0)
	var a_par := thrust - drag + grav.dot(f)
	var a_perp := up * (_n * G * turn_k) + (grav - f * grav.dot(f))
	speed = maxf(4.0, speed + a_par * delta)
	# turn the flight path (and the plane with it) by the perpendicular accel
	var w := f.cross(a_perp) / V
	var wl := w.length()
	if wl > 1e-5:
		orient = orient.rotated(w / wl, wl * delta).orthonormalized()
		if man == M_LOOP:
			_loop_turned += absf(w.dot(orient.x)) * delta
	turn_rate = w.y
	_derive_angles()
	position += forward3() * speed * delta
	_track_loop()
	# ---- G effects: a slow, light grey-out above the G tolerance (never a
	# loss of control), a subtle red-out under strong negative G
	var g_tol := float(cfg.get("g_tol", 8.0))
	if g_load > g_tol:
		gloc = minf(0.45, gloc + (g_load - g_tol) * 0.08 * delta)
	else:
		gloc = maxf(0.0, gloc - 0.5 * delta)
	if g_load < -2.5:
		redout = minf(0.25, redout + (-2.5 - g_load) * 0.15 * delta)
	else:
		redout = maxf(0.0, redout - 0.5 * delta)
	# ---- ceiling
	var ceiling := maxf(float(cfg["ceiling"]), ceiling_min)
	if position.y > ceiling:
		position.y = ceiling
		if f.y > 0.0:
			orient = orient.rotated(orient.x, -f.y * 2.0 * delta)
	# ---- collisions: the ground, the sea, buildings, cliffs = death
	var floor_y := float(cfg["clearance"])
	if ground != null:
		floor_y += ground.height(position.x, position.z)
	if position.y < floor_y:
		if bool(cfg["crashes"]):
			crash()
			return
		position.y = floor_y + 1.0
		if f.y < 0.0:
			orient = orient.rotated(orient.x, -f.y)
	if chunks != null:
		var push := chunks.collide(position.x, position.z, RADIUS * 0.6, position.y - 1.0)
		if push != Vector2.ZERO:
			if bool(cfg["crashes"]):
				crash()
				return
			position.x += push.x
			position.z += push.y
		near_tall = chunks.nearest_tall(position.x, position.z, position.y - 6.0, 90.0)
		if position.y < CityGen.LOW_ALT and near_tall < 44.0:
			lowfly_time += delta
			lowfly_grace = 1.2
		else:
			lowfly_grace -= delta
			if lowfly_grace <= 0.0:
				lowfly_time = maxf(0.0, lowfly_time - delta * 3.0)
		multiplier = 1 + mini(3, int(lowfly_time / 1.2))
	_guns_and_effects(delta)


## Stick flying (player, autopilot): roll command and G for this frame.
##  assisted - the stick asks for a bank angle (soft for small moves, see
##             FlightTuning.axis); near full deflection the plane keeps
##             rolling (a flip); released, it rolls back to wings level and
##             the nose eases back to the horizon. Bank = turn: the pilot
##             pulls the G a level turn needs, stick Y adds / removes G.
##  manual   - the stick asks for a roll rate and holds the bank when
##             released; stick Y is G on top of 1 G, no levelling.
var _sp_roll := 0.0
var _sp_n := 1.0


func _stick_roll_pitch(stick: Vector2, f: Vector3, bank: float, cos_g: float, turn_k: float, max_g: float) -> void:
	var manual := brain == null and controls != null and not controls.assisted and not autopilot
	var sx := stick.x
	var sy := stick.y
	var released := absf(sx) < 0.02 and absf(sy) < 0.02
	if manual:
		_sp_roll = -sx
		_sp_n = 1.0 + sy * (max_g - 1.0) if sy >= 0.0 else 1.0 + sy * 3.5
		return
	if absf(f.y) > 0.96:
		_sp_roll = -sx # straight up / down: plain roll
	elif absf(sx) >= FlightTuning.flip_stick:
		_sp_roll = -signf(sx) # full deflection: keep rolling (flip)
	else:
		# a hard pull needs more bank for a level turn (acos 1/n): full stick +
		# full pull = a hard, level turn rather than a climbing spiral
		var bank_lim := maxf(deg_to_rad(FlightTuning.bank_max_deg), acos(1.0 / maxf(_n, 1.0)) + 0.06)
		var target := -sx / FlightTuning.flip_stick * bank_lim
		var gain := FlightTuning.auto_level if absf(sx) < 0.02 else FlightTuning.bank_gain
		_sp_roll = clampf(wrapf(target - bank, -PI, PI) * gain, -1.0, 1.0)
	var n_level := cos_g / (maxf(cos(bank), 0.35) * turn_k) if absf(bank) < PI * 0.5 else 0.0
	if released and absf(bank) < PI * 0.5:
		# the nose eases back to the horizon
		n_level -= asin(clampf(f.y, -1.0, 1.0)) * FlightTuning.nose_level
		_sp_n = maxf(n_level, -0.5)
	elif sy >= 0.0:
		_sp_n = n_level + sy * (max_g - n_level)
	else:
		_sp_n = n_level + sy * (n_level + 2.5)


## Natural loops / flips (for tricks, missions): nose up past vertical, over
## the top inverted, down, and back to level within 14 s.
func _track_loop() -> void:
	var f := forward3()
	match _loop_state:
		0:
			if f.y > 0.85:
				_loop_state = 1
				_loop_t0 = _t
		1:
			if orient.y.y < -0.3:
				_loop_state = 2
		2:
			if f.y < -0.4:
				_loop_state = 3
		3:
			if absf(f.y) < 0.35 and orient.y.y > 0.5:
				_loop_state = 0
				if man != M_LOOP:
					trick.emit("LOOP")
	if _loop_state != 0 and _t - _loop_t0 > 14.0:
		_loop_state = 0


## Hitting anything is fatal.
func crash() -> void:
	if not alive:
		return
	# whoever was shooting at you in the last 6 s gets the kill
	if last_hit_by != null and Time.get_ticks_msec() - int(hits.get(last_hit_by, 0)) > 6000:
		last_hit_by = null
	health = 0.0
	_die(2.6)


func _guns_and_effects(delta: float) -> void:
	# ---- guns (300 rounds, then a reload)
	fire_cd -= delta
	if reloading > 0.0:
		reloading -= delta
		if reloading <= 0.0:
			ammo = float(cfg["cannon"])
	var want_fire := (in_fire if brain != null else (controls != null and controls.fire)) and not autopilot
	if want_fire and fire_cd <= 0.0 and combat != null and reloading <= 0.0 and ammo >= 1.0:
		ammo -= 1.0
		if ammo < 1.0:
			reloading = float(cfg["reload"])
		fire_cd = FIRE_INTERVAL
		gun_side = -gun_side
		var muzzle := position + forward3() * 16.0 + right() * (4.0 * gun_side)
		shots_fired += 1
		combat.shoot(self, muzzle, forward3(), speed)
	# ---- effects
	if fx != null:
		smoke_cd -= delta
		if health < max_health * 0.4 and smoke_cd <= 0.0:
			smoke_cd = 0.09
			fx.smoke(position - forward3() * 14.0, 1)
		var vb := visual_basis()
		# wingtip vortices: faint in level flight, bright in hard pulls
		var vk := clampf((g_load - 2.0) / 4.5, 0.0, 1.0)
		if trails != null:
			trails.add(0, position + vb * Vector3(-_tip.x, _tip.y, _tip.z), 0.2 + 0.8 * vk)
			trails.add(1, position + vb * _tip, 0.2 + 0.8 * vk)
		elif vk > 0.45 and cam != null and position.distance_squared_to(cam.global_position) < 1400.0 * 1400.0:
			for sx in [-1.0, 1.0]:
				fx.spawn(position + vb * Vector3(_tip.x * sx, _tip.y, _tip.z), Vector3.ZERO, 0.5 + vk * 0.5, 1.4, Fx.TRAIL)
		# jet flame only: the propeller fighters have none
		if not voxel_style and (is_player or cam == null or position.distance_squared_to(cam.global_position) < 2500.0 * 2500.0):
			fx.afterburner(position + vb * Vector3(0.0, 2.5, 20.0), forward3(), boosting)
		# sea spray when skimming the water
		if position.y < 45.0 and CityGen.is_water_w(position.x, position.z):
			fx.spray(Vector3(position.x, 0.5, position.z) - forward() * 10.0, 1.0 - position.y / 45.0)
	# ---- visual
	stack.basis = visual_basis()
	stack.bank = 0.0
	var vteam := debug_team if is_player and debug_team >= 0 else team
	var vkind := debug_kind if is_player and debug_kind != "" else VoxelPlane.kind_for(vteam, plane)
	if voxel_style and (model != null or VoxelPlane.prepare(vkind)):
		if model == null:
			model = VoxelModel.new().setup(vteam, vkind)
			add_child(model)
			stack.visible = false
		model.animate(visual_basis(), delta, 1.0 if (invuln > 0.0 and int(_t * 20.0) % 2 == 0 and invuln < 0.8) else 0.0)
	elif model != null:
		model.queue_free()
		model = null
		stack.visible = true
	if vapor != null:
		vapor.basis = stack.basis
		var near := is_player or cam == null or position.distance_squared_to(cam.global_position) < 2000.0 * 2000.0
		var kc := 0.0
		var kw := 0.0
		if near and alive:
			# vapour cone close to (or past) top speed, thicker low in humid air
			var hum := 1.0 - clampf(position.y / 9000.0, 0.0, 0.4)
			kc = smoothstep(0.93, 1.03, speed / boost_speed()) * hum
			# wing vapour in hard pulls at speed
			kw = smoothstep(4.2, 7.0, g_load) * clampf(speed / base_speed(), 0.0, 1.0) * hum
			if _force_vapor:
				kc = 1.0
				kw = 1.0
		vapor.set_k(kc, kw)
	stack.flash = 1.0 if (invuln > 0.0 and int(_t * 20.0) % 2 == 0 and invuln < 0.8) else 0.0


## Destroyed (shot down or crashed): explosion, debris; the pilot ejects.
func _die(big: float = 2.2) -> void:
	health = 0.0
	alive = false
	visible = false
	if fx != null:
		fx.explosion(position, big)
		fx.debris(position, 14)
	if is_player:
		Sfx.play("big_explode", 0.0)
	else:
		Sfx.play_at("big_explode", position, 2.0)
	ejected.emit(position)
	died.emit()


var _ap_axis := 0.0
var _ap_cd := 0.0
var _ap_rng := RandomNumberGenerator.new()


## Attract-mode / test autopilot: follow the street grid, sometimes turn.
func _autopilot_heading(delta: float) -> float:
	_ap_cd -= delta
	var q := PI * 0.5
	if absf(wrapf(yaw - _ap_axis, -PI, PI)) > q * 1.5:
		_ap_axis = round(yaw / q) * q
	var along_z := absi(roundi(_ap_axis / q)) % 2 == 0
	var gx := fposmod(position.x + 32.0, 64.0) - 32.0
	var gz := fposmod(position.z + 32.0, 64.0) - 32.0
	if _ap_cd <= 0.0 and absf(gx) < 6.0 and absf(gz) < 6.0:
		_ap_cd = 1.5
		var r := _ap_rng.randf()
		if r < 0.25:
			_ap_axis += q
		elif r < 0.5:
			_ap_axis -= q
		along_z = absi(roundi(_ap_axis / q)) % 2 == 0
	var rgt := Vector2(cos(_ap_axis), -sin(_ap_axis))
	var off := Vector2(gx, 0.0) if along_z else Vector2(0.0, gz)
	return _ap_axis + clampf(off.dot(rgt) * 0.04, -0.6, 0.6)


func damage(amount: float, attacker: Object = null) -> void:
	if not alive:
		return
	health -= amount
	if attacker != null and attacker != self:
		last_hit_by = attacker
		hits[attacker] = Time.get_ticks_msec()
		if "damage_dealt" in attacker:
			attacker.damage_dealt += amount
	damaged.emit(amount)
	if is_player:
		Sfx.play("hurt", -2.0)
		if cam != null:
			cam.add_shake(4.0 + amount * 0.25)
	if health <= 0.0:
		_die()
