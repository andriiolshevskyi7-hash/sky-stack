class_name Jet
extends Node3D
## A propeller fighter (the player's and every bot's): one flight model.
## Flight (all views): stick X banks and turns, stick Y pitches (+ = climb).
## The player's stick comes from the controls (assisted stick), a bot's
## from its brain / the Instructor. Tricks: loop (LOOP button). Flares
## (double tap) decoy missiles.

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
## The mountain map: the mountains under every plane, the propeller-fighter look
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
## The tuning's engine numbers scale it (top_speed: vmil / vab; thrust:
## more push and the same parasite drag balance, so mostly quicker
## acceleration). refresh_physics() re-applies them (the Physics panel).
func set_physics(ph: Dictionary) -> void:
	_phys_base = ph
	phys = ph.duplicate()
	var ts := FlightTuning.top_speed
	phys["vmil"] = float(ph["vmil"]) * ts
	phys["vab"] = float(ph["vab"]) * ts
	var vs: float = phys["vs"]
	var vmil: float = phys["vmil"]
	var vab: float = phys["vab"]
	_ki = G * float(phys["ind"]) * vs * vs
	_t_mil = float(phys["tw"]) * G
	_cd = maxf(1e-6, (_t_mil - _ki / (vmil * vmil)) / (vmil * vmil))
	_t_ab = _cd * vab * vab + _ki / (vab * vab)
	var th := FlightTuning.thrust
	_t_mil *= th
	_t_ab *= th
	_cd *= th


var _phys_base := {}


func refresh_physics() -> void:
	if not _phys_base.is_empty():
		set_physics(_phys_base)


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
	_alt_hold = NAN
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
	return man != M_NONE or _wt_loop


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
	return controls.stick if controls != null else Vector2.ZERO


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
	if steer_home:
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
	var max_g: float = float(phys.get("max_g", 7.0)) * FlightTuning.g_mult
	var agile: float = phys.get("agile", 4.0)
	var n_avail := (V / vs) * (V / vs)
	var soft := clampf((V / vs - 0.7) / 0.6, 0.15, 1.0) # controls go soft near the stall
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
				_screen_steer(stick, f, V, max_g, _roll_limits(soft, agile), delta)
				n_cmd = _sp_n
	# roll with inertia
	if man == M_NONE and not _direct:
		# the player's stick (and the autopilot): the steering picks a roll
		# rate that stops right on the wanted bank (no overshoot, no wobble);
		# a tuned top rate and a limited roll acceleration give it weight
		var rl := _roll_limits(soft, agile)
		_roll_rate = move_toward(_roll_rate, clampf(_sp_rate, -rl.x, rl.x), rl.y * delta)
	else:
		var roll_max: float = float(phys.get("roll", 3.0)) * soft * (1.0 + 0.5 * assist)
		_roll_rate = lerpf(_roll_rate, roll_cmd * roll_max, 1.0 - exp(-delta * agile * 1.6))
	orient = orient.rotated(f, -_roll_rate * delta) # positive rate rolls left wing down
	# G with inertia, limited by lift available at this speed and by the airframe
	var n_lim := minf(max_g, n_avail)
	# stall only when really slow AND asking for more lift than there is
	# (holding the height counts); ease off = quick recovery
	var n_ask := _sp_load if (man == M_NONE and not _direct) else n_cmd
	stalling = n_ask > n_avail and V < vs and n_ask > 0.9
	if stalling:
		n_lim = n_avail * 0.75 # past the critical angle: lift collapses
		soft = maxf(soft, 0.5)
	n_cmd = clampf(n_cmd, -minf(max_g * 0.45, n_avail * 0.6), n_lim)
	_n = lerpf(_n, n_cmd, 1.0 - exp(-delta * agile * 1.3 * (1.0 if _direct else FlightTuning.g_response * FlightTuning.response)))
	g_load = _n
	# visual angle of attack
	aoa = lerpf(aoa, clampf(_n / maxf(n_avail, 0.2), -0.3, 1.2) * 0.22, 1.0 - exp(-delta * 6.0))
	# forces per unit mass
	# induced drag from the lift that really bends the path (stick flying:
	# the turn assist's share too, so a hard turn still costs speed)
	var stick_fly := not _direct and man == M_NONE
	# (stick flying: the pull the path takes; a push costs little)
	var n_drag := (maxf(_sp_n, 0.0) + 0.3 * maxf(-_sp_n, 0.0)) if stick_fly else _n
	n_drag = minf(n_drag, n_lim)
	var drag := _cd * V * V + _ki * float(cfg.get("bleed", 0.6)) * FlightTuning.turn_bleed * n_drag * n_drag / (V * V)
	var up := orient.y
	var grav := Vector3(0, -G, 0)
	# mass: thrust and drag push a heavier plane slower (top speed stays);
	# a climb costs / a dive gives speed by the tuning's multipliers
	var gpar := grav.dot(f)
	gpar *= FlightTuning.climb_bleed if gpar < 0.0 else FlightTuning.dive_gain
	var a_par := (thrust - drag) / maxf(0.2, FlightTuning.mass) + gpar
	var a_perp := up * (_n * G * turn_k) + (grav - f * grav.dot(f))
	if stick_fly:
		# stick flying: the path bends the way the steering asks (the bank
		# turns it, the stick lifts / lowers it against the horizon), as far
		# as the lift at this speed allows
		var gp := grav - f * grav.dot(f)
		var need := _sp_want - gp
		var nl := need.length() / G
		if nl > n_lim and nl > 1e-3:
			need *= n_lim / nl
		a_perp = gp + need
	speed = maxf(4.0, speed + a_par * delta)
	# turn the flight path (and the plane with it) by the perpendicular accel
	var w := f.cross(a_perp) / V
	var wl := w.length()
	if wl > 1e-5:
		orient = orient.rotated(w / wl, wl * delta).orthonormalized()
		if man == M_LOOP:
			_loop_turned += absf(w.dot(orient.x)) * delta
	# too slow to fly (a hammerhead, the top of a slow loop): the nose
	# falls through towards the ground and the plane picks up speed again,
	# it never hangs on its propeller
	var v_fall := vs * 0.85
	if V < v_fall:
		var ax := f.cross(Vector3.DOWN)
		if ax.length_squared() < 0.01:
			ax = orient.x
		var kf := (1.0 - V / v_fall) * 3.5
		orient = orient.rotated(ax.normalized(), kf * delta).orthonormalized()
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


## Stick flying (player, autopilot), like a heavy real plane with a helper:
## stick X = bank, in proportion (full = bank_max, never a roll), and the
## bank turns the plane by itself (no pull needed, the height holds);
## stick Y = the nose up / down against the horizon (a target flight-path
## angle, reached in about a second; never relative to the bank). Let go:
## the wings roll back level in 2.5-3 s without overshoot (the nose sags a
## little out of a big bank), a climb carries on for a moment, then the
## height holds. Sets _sp_want (path accel), _sp_load / _sp_n (G) and
## _sp_rate (roll rate, rad/s).
var _sp_n := 1.0
var _sp_load := 1.0
var _sp_rate := 0.0
var _sp_wv := 0.0 # path pitch rate (rad/s), eased
var _sp_want := Vector3.ZERO # the path bend the steering asks for (accel)
var _alt_hold := NAN


## Top roll rate (x) and roll acceleration (y), rad/s and rad/s^2.
func _roll_limits(soft: float, agile: float) -> Vector2:
	return Vector2(deg_to_rad(FlightTuning.roll_rate_deg) * clampf(float(phys.get("roll", 3.0)) / 3.2, 0.7, 1.35) * soft,
		deg_to_rad(FlightTuning.roll_accel_deg) * clampf(agile / 4.0, 0.7, 1.3) / maxf(0.2, FlightTuning.inertia))


## Nose (path) acceleration limit, rad/s^2.
func _pitch_accel() -> float:
	return deg_to_rad(FlightTuning.pitch_accel_deg) / maxf(0.2, FlightTuning.inertia)


## Bank angle against the horizon, rad (+ = right wing down).
func bank_angle() -> float:
	var f := forward3()
	var rh := f.cross(Vector3.UP)
	if rh.length_squared() < 1e-4:
		return 0.0
	var up_p := rh.normalized().cross(f).normalized()
	return up_p.signed_angle_to(orient.y, f)


func _screen_steer(stick: Vector2, f: Vector3, V: float, max_g: float, rl: Vector2, delta: float = 1.0 / 60.0) -> void:
	if FlightTuning.wt_mode() and not steer_classic and not autopilot and not steer_home:
		_wt_steer(stick, f, V, max_g, rl, delta)
		return
	_wt_loop = false
	var rh := f.cross(Vector3.UP)
	if rh.length_squared() < 1e-4:
		rh = orient.x # straight up / down (a loop exit): the wings' line
	rh = rh.normalized()
	var up_p := rh.cross(f).normalized()
	var gam := asin(clampf(f.y, -1.0, 1.0))
	var sx := clampf(stick.x, -1.0, 1.0)
	var sy := clampf(stick.y, -1.0, 1.0)
	var bank := up_p.signed_angle_to(orient.y, f)
	var bmax := deg_to_rad(FlightTuning.bank_max_deg)
	var held_x := absf(sx) >= 0.02
	# ---- bank: in proportion to the stick; let go = back to level, slower
	var phi_t := signf(sx) * pow(absf(sx), FlightTuning.roll_curve) * bmax
	var lvl := FlightTuning.auto_level == 1
	if not held_x and not lvl:
		phi_t = bank # no auto-level: the bank stays where it was left
	var u_t := (up_p * cos(phi_t) + rh * sin(phi_t)).normalized()
	var err := orient.y.signed_angle_to(u_t, f)
	var rr := rl.x if held_x else minf(rl.x, deg_to_rad(FlightTuning.level_rate_deg))
	var gain := (FlightTuning.roll_gain if held_x else FlightTuning.level_gain) * FlightTuning.response
	var mag := minf(rr, minf(sqrt(2.0 * rl.y * absf(err)) * 0.9, absf(err) * gain))
	_sp_rate = -signf(err) * mag
	# ---- the bank turns the plane (full bank = turn_rate_deg)
	var ab := minf(absf(bank), PI * 0.5)
	var w_h := signf(bank) * deg_to_rad(FlightTuning.turn_rate_deg) * pow(sin(ab) / sin(bmax), FlightTuning.turn_shape)
	# ---- the nose up / down against the horizon
	var sag := 0.0
	if not held_x:
		sag = deg_to_rad(FlightTuning.sag_deg) * sin(ab) * sin(ab)
	var gt := 0.0
	var pg := FlightTuning.path_gain * FlightTuning.response
	if absf(sy) < 0.02 and (not lvl or _keeps_nose()):
		# the player let go: the climb / dive angle stays as it was (the
		# auto-level only rolls the wings level); no auto-level: the same
		gt = gam
		sag = 0.0
		_alt_hold = NAN
	elif absf(sy) >= 0.02:
		gt = sy * deg_to_rad(FlightTuning.climb_deg if sy >= 0.0 else FlightTuning.dive_deg)
		_alt_hold = NAN
	else:
		pg = FlightTuning.release_gain * FlightTuning.response
		if sag > 0.03:
			_alt_hold = NAN
		if is_nan(_alt_hold):
			gt = -sag
			# the climb / dive carries on a moment, then the height is held
			if absf(gam) < deg_to_rad(1.5) and sag <= 0.03:
				_alt_hold = position.y
		else:
			gt = clampf((_alt_hold - position.y) * 0.004, -0.12, 0.12)
	# held: the nose moves at up to pitch_rate; let go: the path eases back
	# to level gently (no hard pull out of a dive)
	# (how far the stick is = how quickly the nose moves)
	var pr := deg_to_rad(lerpf(FlightTuning.release_rate_deg, FlightTuning.pitch_rate_deg, clampf(absf(sy) * 1.5, 0.0, 1.0)))
	# the fastest rate that still stops right on the angle (no overshoot)
	var pe := gt - gam
	var pa := _pitch_accel()
	var wv_t := signf(pe) * minf(pr, minf(sqrt(2.0 * pa * absf(pe)) * 0.85, absf(pe) * pg))
	_sp_wv = move_toward(_sp_wv, wv_t, pa * delta)
	_sp_want = (rh * w_h + up_p * _sp_wv) * V
	_set_load(f, max_g)


## The G that takes for _sp_want: the lift along the wings' up.
func _set_load(f: Vector3, max_g: float) -> void:
	var need := _sp_want - (Vector3(0, -G, 0) - f * (-G * f.y))
	_sp_load = need.length() / G
	_sp_n = clampf(need.dot(orient.y) / G, -1.5, max_g) # a push never reds out


## The player's own let-go keeps the nose where it was (the auto-level
## rolls the wings only); bots, the autopilot and the way home still ease
## the nose back to the horizon.
func _keeps_nose() -> bool:
	return is_player and not autopilot and not steer_home and not steer_classic


## Bots that fly the player's stick (free-flight targets) keep the classic
## steering whatever the player's mode is.
var steer_classic := false
## WT steering state: in a loop (stick held up past the vertical), pushing
## (stick down: the nose goes down without a roll), the eased path rate.
var _wt_loop := false
var _wt_push := false
var _wt_w := Vector3.ZERO


## Stick direction -> bank (as a clock hand): up = wings level, up-right =
## ~45, right = bank_side (~88), down-right = bank_low (~132, half on the
## back), further round = on towards inverted; straight down from level =
## the nose down, no roll (push). How far the stick is = how hard it pulls
## (the path turns towards the cockpit's top at up to pull_rate, once the
## bank is close to the wanted one: it rolls first, then pulls). Height
## holds by itself (the pull is the whole bend). Held up: the nose goes on
## past the vertical into a full loop. Let go: wings level (the shortest
## way, from any attitude) and the nose eases back to the horizon.
func _wt_steer(stick: Vector2, f: Vector3, V: float, max_g: float, rl: Vector2, delta: float) -> void:
	var rh := f.cross(Vector3.UP)
	if rh.length_squared() < 1e-4:
		rh = orient.x
	rh = rh.normalized()
	var up_p := rh.cross(f).normalized()
	var gam := asin(clampf(f.y, -1.0, 1.0))
	var bank := up_p.signed_angle_to(orient.y, f)
	var s := stick.limit_length(1.0)
	var m := s.length()
	var pa := _pitch_accel()
	var resp := FlightTuning.response
	var want := Vector3.ZERO
	if m < 0.02:
		_wt_loop = false
		_wt_push = false
		_wt_release(f, rh, up_p, gam, bank, V, rl, delta)
		_wt_w = _sp_want / maxf(V, 1.0)
		_set_load(f, max_g)
		return
	var th := atan2(s.x, s.y) # 0 = up, +90 = right, 180 = down
	var at := absf(th)
	var sector := deg_to_rad(50.0)
	# ---- the loop: stick up past the vertical = pull on through, no roll
	if at < sector and f.y > 0.8:
		_wt_loop = true
	if _wt_loop and (at >= sector or (orient.y.y > 0.5 and f.y < 0.5)):
		_wt_loop = false
	var w_rate := deg_to_rad(FlightTuning.wt_pull_rate_deg) * m
	if _wt_loop:
		_sp_rate = 0.0
		want = orient.y * w_rate
	else:
		# ---- pull (bank to the stick's clock angle) or push (straight down)
		if _wt_push:
			_wt_push = at > deg_to_rad(125.0)
		else:
			_wt_push = at > deg_to_rad(150.0) and absf(bank) < deg_to_rad(100.0)
		var side := deg_to_rad(FlightTuning.wt_bank_side_deg)
		var low := deg_to_rad(FlightTuning.wt_bank_low_deg)
		var phi := 0.0
		if _wt_push:
			phi = signf(th) * (PI - at) * 0.3
		elif at <= PI * 0.5:
			phi = at / (PI * 0.5) * side
		elif at <= PI * 0.75:
			phi = side + (at - PI * 0.5) / (PI * 0.25) * (low - side)
		else:
			phi = low + (at - PI * 0.75) / (PI * 0.25) * (PI - low)
		phi *= signf(th) if not _wt_push else 1.0
		var u_t := (up_p * cos(phi) + rh * sin(phi)).normalized()
		var err := orient.y.signed_angle_to(u_t, f)
		var mag := minf(rl.x, minf(sqrt(2.0 * rl.y * absf(err)) * 0.9, absf(err) * FlightTuning.roll_gain * resp))
		_sp_rate = -signf(err) * mag
		if _wt_push:
			# the nose down (and a little to the side), never past dive_max
			var dmax := deg_to_rad(FlightTuning.wt_dive_max_deg)
			var wp := deg_to_rad(FlightTuning.wt_push_rate_deg) * m
			var vr := cos(th) * wp
			if gam < -dmax:
				vr = (-dmax - gam) * 2.0
			else:
				vr *= clampf((gam + dmax) / deg_to_rad(10.0), 0.0, 1.0)
			want = up_p * vr + rh * sin(th) * wp
		else:
			# pull towards the cockpit's top as it is now (the clock angle
			# of the real bank), once the bank is close to the wanted one
			var ab := absf(bank)
			var psi := 0.0
			if ab <= side:
				psi = ab / maxf(side, 0.1) * PI * 0.5
			elif ab <= low:
				psi = PI * 0.5 + (ab - side) / maxf(low - side, 0.01) * PI * 0.25
			else:
				psi = PI * 0.75 + (ab - low) / maxf(PI - low, 0.01) * PI * 0.25
			# (up / down follows the stick's angle itself, so straight to
			# the side the height holds while the bank is still rolling in)
			var align := clampf(1.0 - rad_to_deg(absf(err)) / FlightTuning.wt_align_deg, 0.0, 1.0)
			var gain := lerpf(1.0, FlightTuning.wt_turn_gain, absf(sin(psi)))
			# a pull below the horizon (down-right) turns into a descending
			# spiral no steeper than dive_max, never a vertical lock
			var vr := cos(th) * w_rate * align
			if vr < 0.0:
				var dmx := deg_to_rad(FlightTuning.wt_dive_max_deg)
				vr = (-dmx - gam) * 2.0 if gam < -dmx else vr * clampf((gam + dmx) / deg_to_rad(10.0), 0.0, 1.0)
			want = up_p * vr + rh * sin(psi) * signf(bank) * gain * w_rate * align
	_wt_w = _wt_w.move_toward(want, pa * resp * delta)
	_sp_want = _wt_w * V
	_sp_wv = _wt_w.dot(up_p)
	_alt_hold = NAN
	_set_load(f, max_g)


## WT, stick let go: the wings roll level the shortest way (from any
## attitude, inverted too), the bank still turns the plane while it rolls;
## the nose stays where it was (a dive goes on down, a climb goes on up).
## Bots / the autopilot also ease the nose back to the horizon. With
## auto-level off everything stays as it was left.
func _wt_release(f: Vector3, rh: Vector3, up_p: Vector3, gam: float, bank: float, V: float, rl: Vector2, delta: float) -> void:
	var lvl := FlightTuning.auto_level == 1
	var resp := FlightTuning.response
	var ab := absf(bank)
	if lvl:
		var err := -bank
		var rr := minf(rl.x, deg_to_rad(FlightTuning.wt_level_rate_deg))
		var mag := minf(rr, minf(sqrt(2.0 * rl.y * absf(err)) * 0.9, absf(err) * FlightTuning.wt_level_gain * resp))
		_sp_rate = signf(bank) * mag
	else:
		_sp_rate = 0.0
	var w_h := signf(bank) * deg_to_rad(FlightTuning.wt_pull_rate_deg) * FlightTuning.wt_turn_gain * pow(sin(ab), FlightTuning.turn_shape)
	var gt := gam
	if lvl and not _keeps_nose():
		var sag := deg_to_rad(FlightTuning.sag_deg) * sin(ab) * sin(ab)
		if sag > 0.03:
			_alt_hold = NAN
			gt = -sag
		elif is_nan(_alt_hold):
			gt = 0.0
			if absf(gam) < deg_to_rad(1.5):
				_alt_hold = position.y
		if not is_nan(_alt_hold):
			gt = clampf((_alt_hold - position.y) * 0.004, -0.12, 0.12)
	else:
		_alt_hold = NAN
	var pa := _pitch_accel()
	var pr := deg_to_rad(FlightTuning.wt_release_rate_deg)
	var pe := gt - gam
	var wv_t := signf(pe) * minf(pr, minf(sqrt(2.0 * pa * absf(pe)) * 0.85, absf(pe) * FlightTuning.release_gain * resp * 2.0))
	_sp_wv = move_toward(_sp_wv, wv_t, pa * delta)
	_sp_want = (rh * w_h + up_p * _sp_wv) * V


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


## The player's reticle: the guns' convergence point ahead of the nose
## (Combat.CONVERGE), set each frame by the game; INF = none (bots, the
## cockpit view).
var aim_point := Vector3.INF


## Where the rounds go: along the nose, or (the player in the chase view)
## onto the convergence point the reticle shows.
func gun_dir(muzzle: Vector3) -> Vector3:
	var f := forward3()
	if aim_point == Vector3.INF:
		return f
	var d := (aim_point - muzzle).normalized()
	return d if d.angle_to(f) < 0.1 else f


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
		combat.shoot(self, muzzle, gun_dir(muzzle), speed)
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
			if is_player:
				model.add_number("7") # Іній's plane: number 7 on the sides
			add_child(model)
			stack.visible = false
		model.animate(visual_basis(), delta)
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
	stack.flash = 0.0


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
