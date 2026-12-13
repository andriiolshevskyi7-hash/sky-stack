extends Node
## Game root: builds the pixel view, world, HUD and runs the game state machine.

enum State { TITLE, PLAY, PAUSE, OVER, RESULTS, FREECAM }


var state := State.TITLE
var pv: PixelView
var world: Node3D
var cam: GameCamera
var chunks: ChunkManager
var jet: Jet
var fx: Fx
var combat: Combat
var daynight: DayNight
var terrain: MeshInstance3D
## Terrain plane sits below every flat ground layer (see CityGen.Y_ROAD...).
const TERRAIN_Y := -0.5
var world_map: WorldMap
var border_t := 0.0 # seconds outside the warning line
var clouds: Clouds
var speed_lines: SpeedLines
var flash := 0.0
var _chim_t := 0.0
var controls: Controls
var hud: Hud
var menu: Menu
var env: Environment
var sky_mat: ShaderMaterial
var cockpit: Cockpit
var cockpit3d: Cockpit3D
var quality := 2 # graphics quality 0 low, 1 medium, 2 high
var plane_shadows: PlaneShadows
var music: Music
var sound: SoundScape
var trails: Trails
var contrails: Contrails
var wakes: Wakes
var mountains: MountainWorld
var missiles: Missiles
var fleet: Fleet
var match_rules: Match
var bases: Bases
## story campaign: the screens and the running mission
var campaign_ui: CampaignUI
var campaign: CampaignRun
var radio: Radio
var _camp_id := ""
var _player_respawn := -1.0
var kill_feed: Array = [] # [text, age, color]
var intel: Intel
var settings_ui: SettingsScreen
var physics_ui: PhysicsPanel
## Developer free camera (debug builds, hidden menu on the title).
var free_cam: FreeCam
## Free flight («Вільний політ»): the tuning mode, no mission.
var _free_flight := false
var _ff_paused := false
var _ff_snapshot := {}
var banner := ""
var banner_sub := ""
var banner_time := 0.0
var show_debug := false
var popups: Array = [] # [world pos, text, age]
var _hitstop_until := 0
var rng := RandomNumberGenerator.new()
# --shot=<file.png> --frames=<n> [--play] [--cam=1..2] [--time=0..1]: debug screenshots
var _orbit := Vector4.ZERO # yaw, pitch, distance, fov (screenshots)
## --gview=<unit kind|front|convoy>,yaw,pitch,dist[,team[,fov[,kill[,jet height]]]]: camera on a ground unit
var _gview: Array = []
var _god := false # --god (screenshots): the player can't be shot down
var _shot_path := ""
var _shot_frames := 0
var _frame := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	FlightTuning.load_file()
	FlightTuning.apply_globals()
	if OS.has_feature("mobile"):
		Engine.max_fps = 60
	pv = PixelView.new()
	pv.name = "PixelView"
	add_child(pv)
	world = Node3D.new()
	world.name = "World"
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	world.add_to_group("stack_world")
	pv.world_vp.add_child(world)

	cam = GameCamera.new()
	cam.name = "Camera"
	world.add_child(cam)
	cam.mode = Save.cam_mode as GameCamera.Mode
	env = Environment.new()
	sky_mat = ShaderMaterial.new()
	sky_mat.shader = preload("res://shaders/sky.gdshader")
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	cam.environment = env

	terrain = MeshInstance3D.new()
	terrain.name = "Terrain"
	var plane := PlaneMesh.new()
	plane.size = Vector2(40000, 40000)
	terrain.mesh = plane
	var tmat := ShaderMaterial.new()
	tmat.shader = preload("res://shaders/terrain.gdshader")
	terrain.material_override = tmat
	terrain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	terrain.custom_aabb = AABB(Vector3(-20000, -10, -20000), Vector3(40000, 20, 40000))
	world.add_child(terrain)

	chunks = ChunkManager.new()
	chunks.name = "Chunks"
	world.add_child(chunks)

	jet = Jet.new()
	jet.name = "Jet"
	world.add_child(jet)

	fx = Fx.new()
	fx.name = "Fx"
	world.add_child(fx)
	combat = Combat.new()
	combat.name = "Combat"
	world.add_child(combat)
	missiles = Missiles.new()
	missiles.name = "Missiles"
	world.add_child(missiles)
	fleet = Fleet.new()
	fleet.name = "Fleet"
	plane_shadows = PlaneShadows.new()
	plane_shadows.name = "PlaneShadows"
	world.add_child(fleet)
	bases = Bases.new()
	bases.name = "Bases"
	world.add_child(bases)
	match_rules = Match.new()
	match_rules.game = self
	add_child(match_rules)
	world_map = WorldMap.new()
	world_map.name = "WorldMap"
	world_map.game = self
	world.add_child(world_map)

	daynight = DayNight.new()
	daynight.name = "DayNight"
	daynight.env = env
	daynight.sky_mat = sky_mat
	daynight.cycle = false
	world.add_child(daynight)
	clouds = Clouds.new()
	clouds.name = "Clouds"
	clouds.daynight = daynight
	world.add_child(clouds)
	speed_lines = SpeedLines.new()
	pv.overlay.add_child(speed_lines)
	plane_shadows.fleet = fleet
	plane_shadows.player = jet
	plane_shadows.daynight = daynight
	world.add_child(plane_shadows)
	sound = SoundScape.new()
	sound.name = "SoundScape"
	sound.game = self
	add_child(sound)
	combat.sound = sound
	music = Music.new()
	music.name = "Music"
	add_child(music)
	cockpit3d = Cockpit3D.new()
	cockpit3d.name = "Cockpit3D"
	cockpit3d.game = self
	add_child(cockpit3d)
	pv.post_mat.set_shader_parameter("cockpit_tex", cockpit3d.texture())
	cockpit = Cockpit.new()
	cockpit.game = self
	pv.overlay.add_child(cockpit)

	controls = Controls.new()
	controls.name = "Controls"
	add_child(controls)
	jet.controls = controls
	jet.cam = cam
	jet.chunks = chunks
	jet.combat = combat
	jet.fx = fx
	trails = Trails.new()
	trails.name = "Trails"
	trails.cam = cam
	world.add_child(trails)
	contrails = Contrails.new()
	contrails.name = "Contrails"
	contrails.cam = cam
	world.add_child(contrails)
	wakes = Wakes.new()
	wakes.name = "Wakes"
	wakes.cam = cam
	world.add_child(wakes)
	jet.trails = trails
	combat.game = self
	combat.jet = jet
	combat.chunks = chunks
	combat.fx = fx
	missiles.game = self
	missiles.jet = jet
	missiles.fx = fx
	fleet.game = self
	fleet.chunks = chunks
	fleet.combat = combat
	fleet.fx = fx
	fleet.missiles = missiles
	fleet.clouds = clouds
	fleet.cam = cam
	fleet.add_player(jet)
	fleet.spawn_point = func(team: int) -> Array:
		var a := rng.randf() * TAU
		var base := jet.position if team == 0 else jet.position + Vector3(cos(a), 0, sin(a)) * 1400.0
		return [Vector3(base.x + rng.randf_range(-200, 200), world_map.spawn_alt(), base.z + rng.randf_range(-200, 200)), rng.randf() * TAU]
	fleet.plane_killed.connect(_on_plane_killed)
	campaign = CampaignRun.new()
	campaign.name = "Campaign"
	campaign.game = self
	add_child(campaign)
	fleet.plane_killed.connect(func(v: Jet, k: Jet, _a: Jet) -> void: campaign.on_plane_killed(v, k))
	combat.fleet = fleet
	combat.bases = bases
	bases.game = self
	bases.fleet = fleet
	bases.combat = combat
	bases.fx = fx
	missiles.fleet = fleet
	missiles.clouds = clouds
	rng.randomize()

	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	hud = Hud.new()
	hud.game = self
	layer.add_child(hud)
	radio = Radio.new()
	radio.name = "Radio"
	radio.game = self
	layer.add_child(radio)
	campaign.event.connect(radio.on_campaign_event)
	fleet.plane_killed.connect(func(v: Jet, k: Jet, _a: Jet) -> void: radio.on_plane_killed(v, k))
	menu = Menu.new()
	layer.add_child(menu)
	intel = Intel.new()
	layer.add_child(intel)
	campaign_ui = CampaignUI.new()
	layer.add_child(campaign_ui)
	physics_ui = PhysicsPanel.new()
	physics_ui.game = self
	layer.add_child(physics_ui)
	physics_ui.changed.connect(_on_tuning_changed)
	physics_ui.targets_toggled.connect(_ff_targets)
	physics_ui.pause_toggled.connect(func(on: bool) -> void: _ff_paused = on)
	physics_ui.applied.connect(func() -> void: _ff_snapshot = FlightTuning.values())
	free_cam = FreeCam.new()
	free_cam.game = self
	layer.add_child(free_cam)
	free_cam.exit_requested.connect(_leave_free_cam)
	settings_ui = SettingsScreen.new()
	layer.add_child(settings_ui)
	settings_ui.changed.connect(func(k: String) -> void: apply_settings(k))
	settings_ui.closed.connect(_settings_closed)
	intel.closed.connect(func() -> void:
		if state == State.PAUSE and not menu.visible:
			_resume())

	controls.cam_pressed.connect(_on_cam)
	controls.pause_pressed.connect(_on_pause)
	controls.flares_pressed.connect(func() -> void:
		if state == State.PLAY and jet.alive and not jet.release_flares() and jet.flares <= 0:
			show_banner("NO FLARES", "", 0.6))
	controls.loop_pressed.connect(func() -> void: jet.loop(false))
	controls.missile_pressed.connect(_on_missile)
	controls.intel_pressed.connect(_on_intel)
	jet.ejected.connect(_on_ejected)
	jet.trick.connect(func(n: String) -> void:
		if state == State.PLAY:
			show_banner(n, "", 0.8))
	jet.died.connect(_on_jet_died)
	jet.damaged.connect(func(a: float) -> void: radio.on_player_hit(a))
	jet.damaged.connect(func(a: float) -> void:
		flash = minf(0.8, flash + 0.25 + a * 0.02)
		Controls.haptic(35 + int(minf(a, 30.0) * 2.0), 0.7))

	world_map.apply(Maps.index_of(Maps.MAIN), true)
	apply_settings("")
	apply_player_plane()
	jet.reset(Vector3.ZERO, 0.0)
	cam.update_cam(0.016, jet, 0.0)
	chunks.focus = cam.ground_point()
	chunks.load_all_now()
	_to_title()
	_parse_args()


## Screenshots: a broadside flyby or a rear view for judging landscape scale.
func _fc_plane_at(dist: float, chase := false) -> void:
	var team := 0 if chase else 1
	var k := VoxelPlane.kind_for_team(team)
	while not VoxelPlane.prepare(k):
		await get_tree().process_frame
	var m := VoxelModel.new().setup(team, k)
	world.add_child(m)
	m.process_mode = Node.PROCESS_MODE_ALWAYS
	var fwd := -free_cam.basis().z
	m.global_position = free_cam.pos + fwd * dist
	var dir := Vector3(fwd.z, 0.0, -fwd.x).normalized() # across the view
	var b := Basis.looking_at(dir, Vector3.UP).rotated(dir, 0.35)
	if chase:
		# Optional scale reference in free-camera stills. Use the actual
		# player model, aligned with the view rather than broadside.
		m.global_position -= free_cam.basis().y * dist * 0.255
		b = free_cam.basis().rotated(fwd, -0.07)
	m.animate(b, 0.0)
	if chase:
		_review_tourer = m


func _parse_args() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			_shot_path = a.substr(7)
		elif a.begins_with("--frames="):
			_shot_frames = int(a.substr(9))
		elif a == "--play":
			start_campaign("m01")
			match_rules.countdown = 0.0
		elif a.begins_with("--freecam"):
			# screenshots: the developer free camera
			# (--freecam=x,y[,height above ground[,yaw deg[,pitch deg]]] on the MAP_SPEC grid)
			start_free_cam()
			if a.length() > 10:
				var fv := a.substr(10).split(",")
				var grid := Vector2(float(fv[0]), float(fv[1]))
				free_cam.teleport(grid)
				if fv.size() == 2 and grid in [Vector2(62, 84), Vector2(55, 66), Vector2(34, 58), Vector2(40, 12), Vector2(62, 21)]:
					continue
				# (the camera stands on the point itself, not south of it)
				var wp := MapGrid.to_world(Vector2(float(fv[0]), float(fv[1])), free_cam.half())
				free_cam.pos.x = wp.x
				free_cam.pos.z = wp.y
				if fv.size() > 2:
					free_cam.pos.y = free_cam.ground_y() + float(fv[2])
				if fv.size() > 3:
					free_cam.yaw = deg_to_rad(float(fv[3]))
				if fv.size() > 4:
					free_cam.pitch = deg_to_rad(float(fv[4]))
		elif a.begins_with("--pixh="):
			pixel_h_override = int(a.substr(7))
			if state == State.FREECAM:
				set_world_style(world_map.current())
		elif a.begins_with("--fcchase=") and state == State.FREECAM and _shot_path != "":
			_fc_plane_at.call_deferred(clampf(float(a.substr(10)), 35.0, 300.0), true)
		elif a == "--fcchase" and state == State.FREECAM and _shot_path != "":
			_fc_plane_at.call_deferred(74.0, true)
		elif a.begins_with("--fcplane="):
			# screenshots: an enemy fighter this far in front of the free
			# camera, flying across the view (--fcplane=metres)
			_fc_plane_at.call_deferred(float(a.substr(10)))
		elif a == "--skymask":
			# screenshots: the sky (and the clouds) as a magenta mask for
			# the palette check
			daynight.sky_mat.set_shader_parameter("mask_sky", true)
			if mountains != null and mountains.clouds != null:
				mountains.clouds.visible = false
			pv.set_outline(0.0)
		elif a == "--afdark":
			# screenshots: our airfield blacked out (mission 12's enemy field)
			_ensure_airfield()
			if airfield != null:
				airfield.dark = true
		elif a == "--bruin":
			# screenshots: the bridges ruined (missions 5-6)
			_ensure_airfield()
			if bridges != null:
				for i in bridges.sites.size():
					bridges.set_ruined(i, true)
		elif a == "--fcstyle":
			free_cam.style_open = true
		elif a == "--fcpoints":
			free_cam.points_open = true
		elif a.begins_with("--fctime="):
			free_cam.time_i = int(a.substr(9))
			free_cam._apply_time()
		elif a.begins_with("--fcfog="):
			free_cam.fog_i = int(a.substr(8))
		elif a == "--fcphoto":
			get_tree().create_timer(2.0).timeout.connect(free_cam.screenshot)
		elif a == "--fchide":
			free_cam.ui_hidden = true
		elif a.begins_with("--free"):
			# screenshots: free flight (--free=panel: with the Physics panel open)
			start_free_flight(a.trim_prefix("--free="))
			if a == "--free=panel":
				physics_ui.press("open")
		elif a == "--botprobe":
			_bot_probe.call_deferred()
		elif a == "--crash":
			_crash_test = true
		elif a == "--stickdemo":
			_stick_demo = true
		elif a.begins_with("--stick="):
			# screenshots: hold the joystick at x,y (-1..1, y + = down)
			var sv := a.substr(8).split(",")
			_stick_demo = true
			_stick_at = Vector2(float(sv[0]), float(sv[1]))
		elif a == "--god":
			_god = true
		elif a.begins_with("--orbit="):
			# screenshots: camera on an orbit around the player's plane
			var ov := a.substr(8).split(",")
			_orbit = Vector4(float(ov[0]), float(ov[1]), float(ov[2]), float(ov[3]) if ov.size() > 3 else 40.0)
			_god = true
		elif a.begins_with("--gview="):
			_gview = a.substr(8).split(",")
			_god = true
		elif a == "--fight":
			_fight_test = true
		elif a == "--hangar":
			_open_hangar()
		elif a.begins_with("--campaign"):
			# --campaign | --campaign=brief,m04 | --campaign=play,m04[,phase]
			# | --campaign=result,m04,rating (a sample result screen)
			var cv := a.substr(11).split(",") if a.length() > 11 else PackedStringArray()
			var cpage := cv[0] if cv.size() > 0 else ""
			var cid := cv[1] if cv.size() > 1 else "m01"
			match cpage:
				"brief":
					_open_briefing(cid)
				"play":
					start_campaign(cid, int(cv[2]) if cv.size() > 2 else 0)
				"result":
					var rt := int(cv[2]) if cv.size() > 2 else 7
					campaign_finished.call_deferred({"id": cid, "ok": rt > 0, "reason": "C_FAIL_CRASHED", "phase": 1, "phases": 3,
						"rating": rt, "variant": 0, "parts": {"time": 0.8, "hull": 0.55, "acc": 0.6, "bonus": 0.5},
						"stats": {"time": 486.0, "hull": 0.55, "shots": 420, "hits": 76, "bonus_done": 1, "bonus_total": 2},
						"bonus": [[tr("C_BONUS_HULL") % 60, false], [tr("C_BONUS_TIME") % "10:00", true]]})
				_:
					_open_campaign()
		elif a.begins_with("--lang="):
			Save.settings["lang"] = Save.LANGS.find(a.substr(7))
			Save.apply_language()
		elif a.begins_with("--map="):
			world_map.apply(int(a.substr(6)))
			apply_settings("")
		elif a.begins_with("--at="):
			var v := a.substr(5).split(",")
			jet.position = Vector3(float(v[0]), float(v[2]) if v.size() > 2 else jet.position.y, float(v[1]))
		elif a == "--nocount":
			match_rules.countdown = 0.0
		elif a.begins_with("--cam="):
			cam.mode = int(a.substr(6)) as GameCamera.Mode
		elif a == "--settings":
			_open_pause()
			_open_settings()
		elif a == "--touch":
			controls.touch_seen = true
		elif a.begins_with("--look="):
			var lv := a.substr(7).split(",")
			controls.debug_look = Vector2(float(lv[0]), float(lv[1]) if lv.size() > 1 else 0.0)
		elif a.begins_with("--vkind="):
			Jet.debug_kind = a.substr(8)
		elif a.begins_with("--vteam="):
			Jet.debug_team = int(a.substr(8))
		elif a == "--nofog":
			cam.fog_enabled = false
		elif a == "--nodebug":
			show_debug = false
		elif a == "--auto":
			jet.autopilot = true
		elif a.begins_with("--time="):
			daynight.t = float(a.substr(7))
		elif a.begins_with("--alt="):
			jet.position.y = float(a.substr(6))


## --botprobe: two bot pairs dogfight on the winter map, log every second
## (tuning the bot AI).
func _bot_probe() -> void:
	start_campaign("m01")
	match_rules.countdown = 0.0
	campaign.stop()
	fleet.clear_bots()
	jet.position.y = 3200.0
	jet.invuln = 999.0
	jet.autopilot = true
	var aces := fleet.spawn_pair(0, 0.95, BotBrain.DOGFIGHTER, Vector3(0, 3000, 0), PI)
	var rooks := fleet.spawn_pair(1, 0.1, BotBrain.DOGFIGHTER, Vector3(0, 3100, -900), 0.0)
	var a: Jet = aces[0]
	var b: Jet = rooks[0]
	for i in 100:
		if i % 10 == 9:
			print("PAIRS t=%d aces dmg=%.0f k=%d alive=%s,%s | rooks dmg=%.0f k=%d alive=%s,%s" % [i, aces[0].damage_dealt + aces[1].damage_dealt, aces[0].kills + aces[1].kills, aces[0].alive, aces[1].alive, rooks[0].damage_dealt + rooks[1].damage_dealt, rooks[0].kills + rooks[1].kills, rooks[0].alive, rooks[1].alive])
		await get_tree().create_timer(1.0).timeout
		for j in [a, b]:
			var o: Jet = b if j == a else a
			var to: Vector3 = o.position - j.position
			print("PROBE t=%d %s y=%.0f v=%.0f g=%.1f dist=%.0f off=%.2f roll=%.0f pitch=%.0f st=%d dmg=%.0f stick=%s" % [i, "ACE" if j == a else "ROOK", j.position.y, j.speed, j.g_load, to.length(), j.forward3().angle_to(to), rad_to_deg(j.roll), rad_to_deg(j.pitch), j.brain.state, j.damage_dealt, j.in_stick])
	get_tree().quit()


var _fight_test := false
var _crash_test := false
var _stick_demo := false
var _stick_at := Vector2(0.55, -0.35)
var _stall_warn := 0.0
var _was_locked := false


## --fight (screenshots only): sit behind an enemy and shoot, so combat
## effects and HUD markers show up in review captures.
func _fight_tick() -> void:
	if not _fight_test or state != State.PLAY:
		return
	jet.invuln = 999.0
	if _frame == _shot_frames / 3 or _frame == _shot_frames * 2 / 3:
		for pl in fleet.planes:
			if pl.alive and pl.team == 1:
				jet.position = pl.position - pl.forward3() * 110.0 + Vector3(0, 6, 0)
				jet.set_attitude(pl.yaw, pl.pitch)
				break
	controls.fire = _frame > _shot_frames * 2 / 3


## Heat haze behind the nozzles: the player's and the 3 nearest planes on
## screen, stronger with the afterburner (post shader distortion).
## Map art style: the winter mountains (MountainWorld, voxel propeller
## fighters, painted pixels with a dithered tone pass) or the island world.
## Developer: the pixel height of the mountain maps' render instead of the
## map's own (free camera PIX button, --pixh=N), 0 = the map's.
var pixel_h_override := 0
## The map is drawn in the pixel-art style (Valdmark): no film grain.
var pixel_art := false


# Daylight studies around Cold Harbour and the home airfield. Fade back to the campaign palette
# before the next landmark. Keep the quality cap and explicit PIX overrides.
var _landscape_hd := false
var _harbour_weight := -1.0
var _alpine_weight := -1.0
var _review_tourer: VoxelModel

func _update_landscape_style() -> void:
	var weight := 0.0
	var alpine := 0.0
	if pixel_art and mountains != null and mountains.valdmark:
		var offset := cam.global_position - MountainWorld.Harbour.ORIGIN
		weight = 1.0 - smoothstep(2200.0, 4200.0, Vector2(offset.x, offset.z).length())
		var daylight := smoothstep(0.10, 0.36, daynight.sun_elevation()) * (1.0 - daynight.overcast)
		weight *= daylight
		if _free_flight or state == State.FREECAM:
			var eye := Vector2(cam.global_position.x, cam.global_position.z)
			alpine = daylight * (1.0 - smoothstep(2700.0, 4600.0, eye.distance_to(Airfield.SITE)))
	if is_instance_valid(_review_tourer):
		_review_tourer.show_tourer(alpine > 0.5)
	if jet != null and jet.model != null:
		jet.model.show_tourer(alpine > 0.5)
	if alpine != _alpine_weight:
		_alpine_weight = alpine
		RenderingServer.global_shader_parameter_set("alpine_light", alpine)
		if alpine > 0.0 and sky_mat.get_shader_parameter("alpine_sky") == null:
			sky_mat.set_shader_parameter("alpine_sky", load("res://assets/style/alpine_sky.png"))
		if mountains != null and mountains.forest != null:
			mountains.forest.painted = alpine > 0.5
		if airfield != null:
			airfield.show_groves(alpine > 0.0)
			for parked in airfield.planes:
				parked.show_tourer(alpine > 0.5)
	if weight != _harbour_weight:
		_harbour_weight = weight
		RenderingServer.global_shader_parameter_set("harbour_summer", weight)
		if weight > 0.0 and sky_mat.get_shader_parameter("summer_sky") == null:
			sky_mat.set_shader_parameter("summer_sky", load("res://assets/style/harbour_sky.png"))
	# Hysteresis prevents viewport reallocations near the boundary.
	var hd := maxf(weight, alpine) > (0.25 if _landscape_hd else 0.55) and pixel_h_override <= 0
	if hd != _landscape_hd:
		_landscape_hd = hd
		var def: Dictionary = world_map.current()
		var height := pixel_h_override if pixel_h_override > 0 else int(def.get("pixel_h", 0))
		pv.set_style(720 if hd else height, 2 if hd else int(def.get("msaa", 4)))


## The concept style's trims (PROMPT_ART_DIRECTION 5.4: the free camera's
## sliders, kept in the settings as "art"): brightness, saturation,
## contrast, warmth, the contour's strength, the concepts' grading.
## (grade 0: the palette is the concepts' own eyedropper colours; the LUT
## would shift them a second time - PROMPT_PALETTE_MOUNTAINS)
const ART_DEFAULTS := {"bright": 0.0, "sat": 1.0, "contrast": 0.0, "warm": 0.0, "outline": 0.65, "grade": 0.0}


func art_style() -> Dictionary:
	var a := ART_DEFAULTS.duplicate()
	var saved: Variant = Save.settings.get("art", {})
	if saved is Dictionary:
		for k: String in a:
			if (saved as Dictionary).has(k):
				a[k] = float(saved[k])
	return a


## The pixel-art maps (Valdmark) get the concept grading, contour and
## trims; no warm-highlight tint, no extra saturation or S-curve in the
## tone pass, no global contrast boost.
func apply_art_style() -> void:
	var a := art_style()
	var on := pixel_art
	pv.set_post("grade", float(a["grade"]) if on and pv.has_lut else 0.0)
	pv.set_post("st_bright", float(a["bright"]) if on else 0.0)
	pv.set_post("st_sat", float(a["sat"]) if on else 1.0)
	pv.set_post("st_contrast", float(a["contrast"]) if on else 0.0)
	pv.set_post("st_warm", float(a["warm"]) if on else 0.0)
	pv.set_post("tone_tint", 0.0 if on else 1.0)
	pv.set_post("tone_sat", 1.0 if on else 1.12)
	pv.set_post("tone_contrast", 0.0 if on else 0.25)
	if on:
		pv.set_post("contrast", 0.0)
	else:
		pv.set_post("contrast", float(Save.settings.get("contrast", 0.05)))
	pv.set_outline(float(a["outline"]) if on else 0.0)
	# the aircraft in the painted world: stepped light from their own
	# lighter palette (never black in shade)
	RenderingServer.global_shader_parameter_set("plane_pixel", 1.0 if on else 0.0)


func set_world_style(def: Dictionary) -> void:
	var mt: bool = def.get("world", "") == "mountains"
	if mt and mountains == null:
		mountains = MountainWorld.new()
		mountains.name = "Mountains"
		world.add_child(mountains)
	if mt:
		mountains.build(int(def["seed"]), float(def.get("coast_x", -1e9)), str(def.get("kind", "")))
		VoxelPlane.prepare_all() # start voxelising the fighters in the background
	if mountains != null:
		mountains.visible = mt
	terrain.visible = not mt
	chunks.visible = not mt
	Jet.ground = mountains if mt else null
	Jet.voxel_style = mt
	Jet.ceiling_min = float(def.get("ceiling", 0.0))
	StackBatch.no_water = mt
	cam.fog_far_override = float(def.get("fog_far", 0.0))
	_landscape_hd = false
	pv.set_style(int(def.get("pixel_h", 0)) if pixel_h_override <= 0 or not mt else pixel_h_override, int(def.get("msaa", 4)))
	# colour steps of the post pass: few on the painted mountain maps, many
	# (fine steps, no rings across the sky) on the pixel-art Valdmark
	pv.set_post("tone_levels", float(def.get("tone_levels", 15.0)) if mt else 0.0)
	pv.set_post("tone_dither", float(def.get("tone_dither", 0.6)))
	daynight.cloud_shadows = bool(def.get("cloud_shadows", true))
	# searchlights belong to the missions' own places on the ground, not
	# round the camera (the island maps' night-city beams)
	if mt:
		daynight.beam_count = 0
	daynight.pixel_sky = bool(def.get("pixel_sky", false))
	pixel_art = daynight.pixel_sky
	if pixel_art:
		pv.set_post("grain", 0.0)
	else:
		pv.set_post("grain", Save.settings.get("grain", 0.0))
	apply_art_style()
	# fly over the peaks: start / cruise at the map's altitude
	var alt := float(def.get("alt", 0.0))
	if jet != null and jet.cfg.has("cruise"):
		jet.cfg["cruise"] = maxf(float(Save.settings.get("cruise", 220.0)), alt)
		if fleet != null:
			fleet.plane_cfg["cruise"] = jet.cfg["cruise"]


## Planes skimming the sea drag a line of spray on the surface.
func _plane_wakes(planes: Array) -> void:
	if StackBatch.water_frozen:
		return
	for p: Jet in planes:
		if p == null or not is_instance_valid(p) or not p.alive or p.position.y > 40.0:
			continue
		if not CityGen.is_water_w(p.position.x, p.position.z):
			continue
		var k := 1.0 - p.position.y / 40.0
		var at := p.position - p.forward() * 12.0
		wakes.track(p.get_instance_id(), Vector3(at.x, 0.0, at.z), 1.5 + k * 1.5, 1.2 + k * 1.5, 5.0, k)


func _update_heat_haze() -> void:
	var out: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO, Vector4.ZERO, Vector4.ZERO]
	# heat haze behind jet nozzles only (none on the propeller fighters)
	if quality >= 1 and state != State.TITLE and not Jet.voxel_style:
		var cands: Array = []
		for p in fleet.planes:
			if p.alive and p != jet and p.position.distance_squared_to(cam.global_position) < 700.0 * 700.0:
				cands.append(p)
		cands.sort_custom(func(a, b) -> bool: return a.position.distance_squared_to(cam.global_position) < b.position.distance_squared_to(cam.global_position))
		if jet.alive and cam.cockpit_blend < 0.5:
			cands.push_front(jet)
		var focal := (pv.low.y * 0.5) / tan(deg_to_rad(cam.fov) * 0.5)
		var k := 0
		for p: Jet in cands:
			if k >= 4:
				break
			var noz: Array[Vector3] = PlaneArt.nozzles(p.plane)
			var c := Vector3.ZERO
			for v in noz:
				c += v
			c /= noz.size()
			var wp: Vector3 = p.position + p.visual_basis() * c - p.forward3() * 5.0
			if cam.is_position_behind(wp):
				continue
			var d := cam.global_position.distance_to(wp)
			var uv: Vector2 = cam.unproject_position(wp) / Vector2(pv.low)
			var r := 6.0 * focal / maxf(d, 1.0) / float(pv.low.y)
			var s := 0.5 + 0.5 * (1.0 if p.boosting else 0.0)
			out[k] = Vector4(uv.x, uv.y, r, s)
			k += 1
	pv.set_post("haze", out)


func _orbit_cam() -> void:
	var vb := jet.visual_basis()
	var d := Vector3(sin(_orbit.x) * cos(_orbit.y), sin(_orbit.y), cos(_orbit.x) * cos(_orbit.y)) * _orbit.z
	cam.global_transform = Transform3D(Basis.IDENTITY, jet.global_position + vb * d).looking_at(jet.global_position, vb.y)
	cam.fov = _orbit.w


func _gview_cam() -> void:
	if not bases.has_ground():
		return
	var k: String = _gview[0]
	var team := int(_gview[4]) if _gview.size() > 4 else 0
	var at := Vector3.ZERO
	var n := 0
	var yaw0 := 0.0
	for u in bases.ground.units:
		if (u.team == team or u.team < 0) and (u.uk == k or (k == "front" and u.front) or (k == "convoy" and u.convoy)):
			at += u.xf.origin
			yaw0 = u.yaw
			n += 1
			if _gview.size() > 6 and _gview[6] == "kill" and _frame == 30:
				u.take_damage(999.0, jet) # wreck screenshots
			if k != "front":
				break
	if n == 0:
		return
	at /= n
	var yaw := float(_gview[1]) + yaw0
	var pitch := float(_gview[2])
	var d := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)) * float(_gview[3])
	cam.global_transform = Transform3D(Basis.IDENTITY, at + d).looking_at(at + Vector3(0, 6, 0), Vector3.UP)
	cam.fov = float(_gview[5]) if _gview.size() > 5 else 40.0
	jet.position = at + Vector3(0, float(_gview[7]) if _gview.size() > 7 else 900.0, 0)


func _shot_tick() -> void:
	if _shot_path == "":
		return
	if _god:
		jet.invuln = 999.0
	if _orbit != Vector4.ZERO:
		_orbit_cam.call_deferred()
	if not _gview.is_empty():
		_gview_cam.call_deferred()
	_fight_tick()
	if _stick_demo:
		controls.dragging = true
		controls.drag_pos = controls.drag_start + _stick_at * controls.drag_radius
		controls.pressed["fire"] = true
	if _crash_test and _frame == 30 and state == State.PLAY:
		jet.position.y = 320.0
		jet.crash()
	_frame += 1
	if _frame == _shot_frames:
		var img := get_viewport().get_texture().get_image()
		img.save_png(_shot_path)
		print("screenshot saved: ", _shot_path)
		print("REVIEW draws=%d objects=%d prims=%dk planes=%d mem=%dMB" % [
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000,
			fleet.planes.size(), OS.get_static_memory_usage() / 1048576])
		if mountains != null and mountains.forest != null:
			var f: FirForest = mountains.forest
			var tn := 0
			for k in f.tiles:
				tn += int(f.tiles[k]["n"])
			print("REVIEW trees=%d tiles=%d in tiles=%d jobs=%d view=%s" % [f.shown(), f.tiles.size(), tn, f._jobs.size(), pv.low])
		if mountains != null and mountains.blocks != null:
			print("REVIEW rock blocks=%d shown=%d" % [mountains.blocks.total, mountains.blocks.shown_n])
		if airfield != null and airfield.built and airfield.kit_mat != null:
			print("REVIEW airfield buildings=%d tris lod0/1/2=%dk/%dk/%dk planes=%d lights=%s" % [Airfield.BUILDINGS.size(), airfield.tris[0] / 1000, airfield.tris[1] / 1000, airfield.tris[2] / 1000, airfield.planes.size(), str(airfield.kit_mat.get_shader_parameter("lights"))])
		if bridges != null and bridges.built:
			print("REVIEW bridges=%d tris lod0/1/2=%dk/%dk/%dk" % [bridges.sites.size(), bridges.tris[0] / 1000, bridges.tris[1] / 1000, bridges.tris[2] / 1000])
			for bs: Dictionary in bridges.sites:
				var bc: Vector2 = bs["center"]
				print("REVIEW bridge %s at grid %.2f, %.2f water %.0f units %d len %.0f" % [(bs["node"] as Node3D).name, (bc.x + 32000.0) / 640.0, (bc.y + 32000.0) / 640.0, float(bs["span"]), int(bs["units"]), float(bs["len"])])
		if mountains != null and mountains.rocks != null:
			print("REVIEW rock kit=%d shown=%d tris=%dk" % [mountains.rocks.total, mountains.rocks.shown_n, mountains.rocks.tris / 1000])
		get_tree().quit()


func _process(delta: float) -> void:
	_shot_tick()
	if _hitstop_until > 0 and Time.get_ticks_msec() > _hitstop_until:
		_hitstop_until = 0
		Engine.time_scale = 1.0
	for pp in popups:
		pp[2] += delta
	for kf in kill_feed:
		kf[1] += delta
	while not kill_feed.is_empty() and kill_feed[0][1] > 6.0:
		kill_feed.pop_front()
	while not popups.is_empty() and popups[0][2] > 1.2:
		popups.pop_front()
	if state == State.PAUSE:
		return
	delta = minf(delta, 0.05)
	# the countdown: everyone already flies (straight, wings level), the
	# player's stick and guns wake up at "0"
	if state == State.PLAY:
		var counting := match_rules.countdown > 0.0
		if counting:
			controls.enabled = false
		elif not controls.enabled and jet.alive:
			controls.enabled = true
	# the radio: waits through the countdown, listens to the battle; quiet
	# outside a mission
	if state == State.PLAY and _in_mission:
		radio.hold = match_rules.countdown > 0.0
		radio.scan(delta)
	elif not _in_mission and radio.mission_id != "":
		radio.end()
	controls.blocked = physics_ui.blocked()
	var frozen := _free_flight and _ff_paused
	if state != State.TITLE and state != State.FREECAM and not frozen:
		jet.step(delta)
	_update_pilot(delta)
	if (state == State.PLAY or state == State.OVER or state == State.RESULTS) and not frozen:
		fleet.step(delta)
	if state == State.PLAY:
		_update_border(delta)
		_stall_warn -= delta
		if jet.alive and jet.stalling and _stall_warn <= 0.0:
			_stall_warn = 0.35
			Controls.haptic(25, 0.4) # the stall horn is a loop (SoundScape)
		if missiles.locked and not _was_locked:
			Controls.haptic(20, 0.3)
		_was_locked = missiles.locked
		match_rules.update(delta)
		if _player_respawn > 0.0:
			_player_respawn -= delta
			if _player_respawn <= 0.0:
				_respawn_player()
	if state == State.FREECAM:
		free_cam.step(delta)
	else:
		cam.update_cam(delta, jet, jet.speed_ratio())
	# the reticle: the guns' convergence point ahead of the nose (where the
	# rounds really go); in level flight the camera centres it, in a
	# manoeuvre it moves with the nose
	if cam.cockpit_blend < 0.5:
		jet.aim_point = jet.position + jet.forward3() * Combat.CONVERGE
	else:
		jet.aim_point = Vector3.INF
	# in the cockpit the own plane stays hidden (the 3D cockpit replaces it)
	cam.look_target = controls.look
	jet.visible = jet.alive and cam.cockpit_blend < 0.6 and state != State.FREECAM
	cockpit.px_k = float(pv.ui_k)
	cockpit.scale = Vector2(pv.ui_k, pv.ui_k)
	cockpit.size = Vector2(pv.low) / float(pv.ui_k)
	cockpit.alpha = cam.cockpit_blend if state != State.TITLE and state != State.FREECAM else 0.0
	cockpit3d.set_size(pv.low)
	cockpit3d.update(delta, cockpit.alpha)
	music.set_mode("battle" if state == State.PLAY or state == State.PAUSE or state == State.OVER else "menu")
	# main menu: the plane parked on the snowy airfield
	if state == State.TITLE:
		_title_scene(delta)
	pv.post_mat.set_shader_parameter("cockpit_alpha", cockpit.alpha if cockpit3d.active else 0.0)
	chunks.radius = 2 if quality == 0 else 3
	var gf := ground_focus()
	chunks.focus = gf
	terrain.position = Vector3(snappedf(gf.x, 256.0), TERRAIN_Y, snappedf(gf.z, 256.0))
	clouds.opacity = lerpf(clouds.opacity, 1.0, 1.0 - exp(-delta * 3.0))
	clouds.mat.set_shader_parameter("near_fade", 260.0)
	fx.clear_columns_far(cam.focus, 900.0)
	_update_landscape_style()
	daynight.focus = gf
	daynight.cam_alt = cam.global_position.y
	RenderingServer.global_shader_parameter_set("px_angle", 2.0 * tan(deg_to_rad(cam.fov) * 0.5) / float(maxi(pv.low.y, 1)))
	daynight.ground_albedo = Vector3(0.42, 0.46, 0.52) # snow
	clouds.focus = gf
	_chim_t -= delta
	if _chim_t <= 0.0:
		_chim_t = 1.0
		chunks.chimney_tops(cam.focus, 450.0, fx.chimneys)
	# post effects: cloud fog, hit flash, speed lines
	pv.set_post("fog", clouds.fog_at(jet.position, delta) if jet.alive else 0.0)
	# god rays towards the sun (high quality, by day, strongest low sun)
	var sp: Vector3 = cam.global_position + daynight.sun_dir() * 10000.0
	var ray_k := 0.0
	if quality >= 2 and not cam.is_position_behind(sp) and daynight.night < 0.9:
		var suv: Vector2 = cam.unproject_position(sp) / Vector2(pv.low)
		pv.set_post("sun_uv", suv)
		var low_sun := 1.0 - clampf(daynight.sun_dir().y / 0.6, 0.0, 1.0)
		ray_k = (1.0 - daynight.night) * (0.18 + 0.42 * low_sun)
		pv.set_post("ray_col", Vector3(daynight.sun_col.r, daynight.sun_col.g, daynight.sun_col.b))
	pv.set_post("rays", ray_k)
	var all_planes: Array = fleet.planes if fleet.planes.has(jet) else fleet.planes + [jet]
	contrails.update_planes(all_planes, delta)
	_plane_wakes(all_planes)
	_update_heat_haze()
	flash = maxf(0.0, flash - delta * 2.0)
	pv.set_post("flash", flash)
	pv.set_post("gblack", jet.gloc if jet.alive and state == State.PLAY else 0.0)
	pv.set_post("gred", jet.redout if jet.alive and state == State.PLAY else 0.0)
	speed_lines.size = Vector2(pv.low)
	speed_lines.strength = lerpf(speed_lines.strength, 1.0 if jet.boosting else 0.0, 1.0 - exp(-delta * 6.0))
	RenderingServer.global_shader_parameter_set("jet_pos", jet.global_position if jet.alive else Vector3(0, -1000, 0))
	RenderingServer.global_shader_parameter_set("jet_yaw", jet.yaw)
	banner_time -= delta
	Sfx.set_engine(state == State.PLAY and jet.alive, jet.speed_ratio())


## Battle-area boundary: warning inside the edge, then the plane is turned
## back automatically after 4 s outside (or at once far outside).
func _update_border(delta: float) -> void:
	if not jet.alive:
		jet.steer_home = false
		return
	var o := world_map.outside(jet.position)
	if o > -WorldMap.BORDER_WARN:
		border_t += delta
	else:
		border_t = 0.0
	if (o > 0.0 and border_t > 4.0) or o > 500.0:
		if not jet.steer_home:
			Sfx.play("warn", -6.0)
		jet.steer_home = true
	elif o < -WorldMap.BORDER_WARN - 200.0:
		jet.steer_home = false


# ------------------------------------------------------------------ states

## Main menu: ВАЛЬДМАРК / «Пілот» over the snowy Valdmark airfield, the
## number 7 fighter parked on it (Airfield). Buttons: the campaign
## (CONTINUE once there is progress), the hangar, the settings.
func _to_title() -> void:
	_leave_free_flight()
	if free_cam != null and free_cam.active:
		free_cam.close()
		hud.visible = true
	state = State.TITLE
	_in_mission = false
	settings_ui.visible = false
	intel.visible = false
	get_tree().paused = false
	jet.autopilot = false
	controls.enabled = false
	controls.reset()
	campaign_ui.close()
	campaign.stop()
	fleet.clear_bots()
	bases.clear()
	match_rules.running = false
	_clear_pilot()
	if world_map.current()["id"] != Maps.MAIN:
		world_map.apply(Maps.index_of(Maps.MAIN))
		apply_settings("")
	if airfield != null:
		airfield.visible = true
	_title_t = 0.0
	menu.open("TITLE_NAME", "TITLE_SUB", [
		["C_CONTINUE" if Campaign.has_progress() else "C_CAMPAIGN", _open_campaign],
		["HANGAR", _open_hangar],
		["FREE_FLIGHT", start_free_flight],
		["SETTINGS", _open_settings_from_title],
	], [], 0.0, false, true)
	if OS.is_debug_build():
		menu.long_press = _open_dev_menu
	Profile.flush()


## The hidden developer menu (debug builds: hold the title on the main menu).
func _open_dev_menu() -> void:
	Sfx.play("ui")
	menu.open("DEV_TITLE", "", [
		["DEV_FREECAM", start_free_cam],
		["DEV_ALPINE", start_free_flight.bind("alpine")],
		["DEV_HANGAR", start_free_cam.bind(true)],
		["DEV_HARBOUR", start_free_flight.bind("harbour")],
		["BACK", _to_title],
	])


## Developer free camera: fly the map without a plane (FreeCam).
func start_free_cam(hangar := false) -> void:
	if not OS.is_debug_build():
		return
	menu.close()
	campaign_ui.close()
	state = State.FREECAM
	hud.visible = false
	controls.enabled = false
	jet.visible = false
	# the camera looks round the campaign's big map (MAP_SPEC), not the
	# small ones the missions still fly on
	world_map.apply(Maps.index_of("valdmark"))
	apply_settings("")
	free_cam.open(cam.global_position, 0.0, -0.32)
	free_cam.teleport(Vector2(62, 84))
	if hangar:
		free_cam._frame_site(Vector2(61.91, 84.073), 9.0, 37.0, 8.0)
		free_cam.ui_hidden = true
	_ensure_airfield()


func _leave_free_cam() -> void:
	free_cam.close()
	hud.visible = true
	daynight.t = world_map.time_of_day()
	_to_title()


var airfield: Airfield
var bridges: Bridges
var _title_t := 0.0


## The menu scene: the plane on the airfield, the camera slowly drifting
## around its nose (the jet itself does not fly on the title).
func _title_scene(delta: float) -> void:
	if mountains == null or not mountains.visible:
		return
	_ensure_airfield()
	_title_t += delta
	var plane_at: Vector3 = airfield.parked_at()
	jet.visible = false
	jet.position = plane_at + Vector3(0, 400, 0) # out of the way, never drawn
	var a := 2.35 + sin(_title_t * 0.07) * 0.12
	var eye := plane_at + Vector3(sin(a) * 74.0, 13.0, cos(a) * 74.0)
	eye.y = maxf(eye.y, mountains.height(eye.x, eye.z) + 6.0)
	# the plane sits right of the middle, the left third is the menu
	var look := plane_at + Vector3(0, 6.0, 0) + (eye - plane_at).cross(Vector3.UP).normalized() * 24.0
	cam.override = null
	cam.snap_to(Transform3D(Basis.IDENTITY, eye).looking_at(look, Vector3.UP), 46.0)


## Our airfield, built once the map is up (the menu, the free camera, free
## flight over Valdmark).
func _ensure_airfield() -> void:
	if mountains == null:
		return
	if airfield == null:
		airfield = Airfield.new()
		airfield.name = "Airfield"
		airfield.process_mode = Node.PROCESS_MODE_ALWAYS
		world.add_child(airfield)
	airfield.daynight = daynight
	if not airfield.built or (airfield.mw != null and airfield.mw.valdmark != mountains.valdmark):
		airfield.built = false
		airfield.build(mountains)
	airfield.visible = true
	# the bridges over the Siver and the pontoon (Valdmark only)
	if bridges == null:
		bridges = Bridges.new()
		bridges.name = "Bridges"
		bridges.process_mode = Node.PROCESS_MODE_ALWAYS
		world.add_child(bridges)
	bridges.daynight = daynight
	if not bridges.built or (bridges.mw != null and bridges.mw.valdmark != mountains.valdmark):
		bridges.built = false
		bridges.build(mountains)
	bridges.visible = true


func _open_hangar() -> void:
	menu.close()
	campaign_ui.show_page("hangar", {"on_back": _to_title})


func _open_settings_from_title() -> void:
	menu.close()
	_settings_from = "title"
	settings_ui.open()


## Where the settings were opened: "title" (main menu) or "pause" (a
## mission). Closing them goes back there, never into a flight.
var _settings_from := "title"


func _settings_closed() -> void:
	Save.store()
	if _settings_from == "pause" and _in_mission:
		_open_pause()
	else:
		_to_title()


## Missiles per load for the mission's plane: its rack scaled by the
## settings slider (6 = as designed).
func plane_missiles() -> int:
	var p := Campaign.plane_index(Campaign.mission(_camp_id)) if _camp_id != "" else Planes.index_of("vireo")
	var st := Planes.stats(p, Profile.levels(p))
	return maxi(1, roundi(float(st["missiles"]) * float(Save.settings["missiles"]) / 6.0))


## Put the player in the mission's plane (stats, upgrades, missiles).
func apply_player_plane() -> void:
	var p := Planes.index_of("vireo")
	if _camp_id != "":
		p = Campaign.plane_index(Campaign.mission(_camp_id))
	var lv := Profile.levels(p)
	jet.apply_plane(p, lv, 0)
	var st := Planes.stats(p, lv)
	missiles.max_missiles = plane_missiles()
	missiles.ammo = missiles.max_missiles
	missiles.lock_time = st["lock_time"]
	Stacks.set_player_shadow(p)


# ------------------------------------------------------------------ campaign

## The campaign screen (acts, days, missions); act -1 = the current one.
func _open_campaign(act: int = -1) -> void:
	get_tree().paused = false
	state = State.TITLE
	_in_mission = false
	menu.close()
	campaign.stop()
	fleet.clear_bots()
	bases.clear()
	match_rules.running = false
	controls.enabled = false
	jet.autopilot = true
	var inf := {"on_open": _open_briefing, "on_back": _to_title}
	if act >= 0:
		inf["act"] = act
	campaign_ui.show_page("campaign", inf)


## Дід's briefing board for a mission (loads its map first).
func _open_briefing(id: String) -> void:
	_camp_id = id
	menu.close()
	var m := Campaign.mission(id)
	world_map.apply(Campaign.map_index(m))
	apply_settings("time")
	campaign_ui.show_page("briefing", {
		"mission": m, "mw": mountains if mountains != null and mountains.visible else null, "half": world_map.half,
		"on_start": func() -> void: start_campaign(id, 0),
		"on_back": func() -> void: _open_campaign(Campaign.act_of(id)),
	})


var _camp_phase := 0


func start_campaign(id: String, from_phase: int = 0) -> void:
	get_tree().paused = false
	campaign.stop()
	_camp_id = id
	_camp_phase = from_phase
	var m := Campaign.mission(id)
	world_map.apply(Campaign.map_index(m))
	match_rules.configure()
	campaign_ui.close()
	start_match()


func _quit_mission() -> void:
	menu.close()
	get_tree().paused = false
	campaign.stop()
	match_rules.running = false
	_open_campaign(Campaign.act_of(_camp_id))


## CampaignRun is done (won or lost): save the progress, show the result.
func campaign_finished(res: Dictionary) -> void:
	state = State.RESULTS
	_in_mission = false
	menu.close()
	match_rules.running = false
	controls.enabled = false
	controls.reset()
	Sfx.set_engine(false, 0.0)
	Sfx.play("clear" if res["ok"] else "gameover")
	var id: String = res["id"]
	if res["ok"]:
		res["new_best"] = Campaign.record(id, int(res["rating"]))
	var nxt := Campaign.next_id(id)
	var inf := {
		"res": res,
		"on_back": func() -> void: _open_campaign(Campaign.act_of(id)),
		"on_retry": func() -> void: start_campaign(id, 0),
		"on_retry_phase": func() -> void: start_campaign(id, int(res.get("phase", 0))),
	}
	if res["ok"] and nxt != "":
		inf["on_next"] = func() -> void: _open_briefing(nxt)
	campaign_ui.show_page("result", inf)


## A campaign mission starts: the world for its map, the ground war (unless
## the mission has none), the player level on the spawn line with the nose
## on the first objective at cruise speed, the camera right behind.
func start_match() -> void:
	menu.close()
	_in_mission = true
	state = State.PLAY
	get_tree().paused = false
	controls.enabled = false # wakes up when the countdown ends
	controls.reset()
	jet.autopilot = false
	trails.clear()
	contrails.clear()
	wakes.clear()
	combat.clear()
	missiles.clear()
	Engine.time_scale = 1.0
	_player_respawn = -1.0
	fleet.clear_bots()
	bases.clear()
	jet.kills = 0
	jet.deaths = 0
	jet.assists = 0
	jet.damage_dealt = 0.0
	jet.base_damage = 0.0
	jet.ground_kills = 0
	jet.shots_fired = 0
	jet.shots_hit = 0
	kill_feed.clear()
	popups.clear()
	_clear_pilot()
	jet.pilot = tr("C_NAME_INIY")
	apply_player_plane()
	border_t = 0.0
	jet.steer_home = false
	daynight.t = world_map.time_of_day()
	fleet.bound_half = world_map.half
	match_rules.start()
	var camp_m := Campaign.mission(_camp_id)
	if mountains != null and mountains.visible and camp_m.get("ground", "war") != "none":
		# the valley's ground war: tanks, pillboxes, AA pits, guns, convoys
		bases.build_ground(mountains, int(world_map.current()["seed"]))
	bases.passive = false
	fleet.extra_targets = func(team: int) -> Array: return bases.alive_targets(1 - team)
	fleet.respawn_delay = [match_rules.respawn_delay(0), match_rules.respawn_delay(1)]
	fleet.spawn_point = match_rules.spawn_point
	var sp: Array = match_rules.spawn_point(0)
	_spawn_player(sp[0], campaign.first_target(camp_m, _camp_phase))
	radio.begin(_camp_id)
	campaign.begin(_camp_id, _camp_phase)
	show_banner(tr("C_MISSION_N") % int(camp_m.get("num", 0)), "«" + tr(camp_m.get("title", "")) + "»", 3.0)


## The player appears at p, wings level, nose towards `toward` (INF = keep
## the spawn heading), at cruise speed; the camera starts right behind.
func _spawn_player(p: Vector3, toward: Vector3) -> void:
	var yaw := 0.0
	if toward != Vector3.INF:
		yaw = atan2(-(toward.x - p.x), -(toward.z - p.z))
	jet.reset(p, yaw)
	jet.position = p
	jet.speed = jet.base_speed()
	jet.invuln = 0.0
	cam.snap_behind(jet)


func _respawn_player() -> void:
	_clear_pilot()
	var sp: Array = match_rules.spawn_point(0)
	_spawn_player(sp[0], Vector3.INF)
	jet.invuln = 1.5
	trails.clear()
	controls.enabled = true
	show_banner("BACK IN THE FIGHT", "", 1.2)


func on_structure_destroyed(s: Object, src: Object) -> void:
	var who: String = src.pilot if src != null and is_instance_valid(src) and "pilot" in src else "Crash"
	var col := Color(0.5, 0.8, 1.0) if s.team == 1 else Color(1.0, 0.45, 0.4)
	kill_feed.append(["%s  >  %s %s" % [tr(who), tr("RED" if s.team == 1 else "BLUE"), tr(bases.kind_name(s.kind))], 0.0, col])


# ------------------------------------------------------------------ bots

func _on_plane_killed(victim: Jet, killer: Jet, _assist: Jet) -> void:
	var kn := killer.pilot if killer != null else tr("Crash")
	var col := Color(0.5, 0.8, 1.0) if (killer != null and killer.team == 0) else Color(1.0, 0.45, 0.4)
	kill_feed.append(["%s  >  %s" % [kn, victim.pilot], 0.0, col])
	if kill_feed.size() > 5:
		kill_feed.pop_front()
	if killer == jet and victim != jet:
		# a short hit-stop and a shake close by
		if Engine.time_scale >= 0.99:
			Engine.time_scale = 0.08
			_hitstop_until = Time.get_ticks_msec() + 60
		if victim.position.distance_to(jet.position) < 450.0:
			cam.add_shake(2.5)


func show_banner(t: String, sub: String = "", time: float = 2.5) -> void:
	banner = t
	banner_sub = sub
	banner_time = time


## Point on the ground the camera is looking at (for streaming).
func ground_focus() -> Vector3:
	return cam.ground_point()


# ------------------------------------------------------------------ ejection

var pilot: Node3D
var _pilot_vel := Vector3.ZERO
var _eject_t := 0.0


var _pilot_stack: SpriteStack
var _ej := {} # ejection cinematic parts: seat, chute, canopy, wreck + velocities
const EJECT_TIME := 2.6


## Every death: a cinematic ejection (2.6 s, tap skips): short slow motion,
## the canopy spins away, the rocket seat fires up out of the burning wreck
## with flame and smoke, the seat falls away, the chute unfolds and swings;
## the wreck falls separately, burning, and explodes on impact.
func _on_ejected(at: Vector3) -> void:
	_clear_pilot()
	Controls.haptic(260, 1.0)
	var up: Vector3 = jet.orient.y if jet.orient.y.y > -0.2 else Vector3.UP
	var fwd: Vector3 = jet.forward3()
	var vel: Vector3 = fwd * jet.speed
	pilot = Node3D.new() # the pilot (+ chute later); camera follows it
	world.add_child(pilot)
	pilot.position = at + up * 3.0
	_pilot_stack = SpriteStack.new()
	_pilot_stack.sheet = "pilot"
	_pilot_stack.visible = false
	pilot.add_child(_pilot_stack)
	var seat := SpriteStack.new()
	seat.sheet = "eseat"
	pilot.add_child(seat)
	var chute := Node3D.new()
	chute.position = Vector3(0, 2.0, 0)
	chute.scale = Vector3(0.05, 0.2, 0.05)
	chute.visible = false
	var cs := SpriteStack.new()
	cs.sheet = "chute"
	chute.add_child(cs)
	pilot.add_child(chute)
	var canopy := Node3D.new()
	var cn := SpriteStack.new()
	cn.sheet = "canopy"
	canopy.add_child(cn)
	world.add_child(canopy)
	canopy.global_transform = Transform3D(jet.orient, at + up * 2.0)
	var wreck := Node3D.new()
	var wk := SpriteStack.new()
	wk.sheet = jet.sheet_name
	wk.variant = jet.skin
	wreck.add_child(wk)
	world.add_child(wreck)
	wreck.global_transform = Transform3D(jet.visual_basis(), at)
	_ej = {
		"seat": seat, "chute": chute, "canopy": canopy, "wreck": wreck,
		"seat_v": Vector3.ZERO, "canopy_v": vel * 0.6 + up * 45.0 - fwd * 20.0,
		"canopy_spin": Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized() * 9.0,
		"wreck_v": vel * 0.85, "wreck_spin": Vector3(randf_range(-0.5, 0.5), randf_range(-1, 1), randf_range(-2.5, 2.5)),
		"wreck_alive": true, "seat_sep": false,
	}
	_pilot_vel = vel * 0.4 + up * 70.0
	_eject_t = 0.0
	fx.eject(at, up, vel * 0.3)
	Sfx.play("boost", -2.0, 1.2)
	# short slow-motion moment
	Engine.time_scale = 0.3
	_hitstop_until = Time.get_ticks_msec() + 450
	cam.override = pilot
	cam.override_offset = -fwd * 60.0 + Vector3(0, -14, 0) + jet.right() * 30.0
	cam.override_look = Vector3(0, 6, 0)


func _clear_pilot() -> void:
	for k in ["canopy", "wreck", "seat_node"]:
		if _ej.has(k) and is_instance_valid(_ej[k]):
			_ej[k].queue_free()
	_ej.clear()
	if pilot != null and is_instance_valid(pilot):
		pilot.queue_free()
	pilot = null
	_pilot_stack = null
	cam.override = null
	cam.override_offset = Vector3(26.0, 10.0, 26.0)
	cam.override_look = Vector3(0, 4, 0)


## Tap during the ejection: jump to the end (chute open, wreck gone).
func skip_eject() -> void:
	if pilot == null or _eject_t >= EJECT_TIME:
		return
	Engine.time_scale = 1.0
	_hitstop_until = 0
	while _eject_t < EJECT_TIME:
		_update_pilot(0.05)


func _update_pilot(delta: float) -> void:
	if pilot == null:
		return
	_eject_t += delta
	var t := _eject_t
	var chute: Node3D = _ej["chute"]
	# --- canopy: spins away and falls
	var canopy: Variant = _ej.get("canopy")
	if canopy != null and is_instance_valid(canopy):
		_ej["canopy_v"] += Vector3(0, -30.0, 0) * delta
		_ej["canopy_v"] *= 1.0 - 0.6 * delta
		canopy.position += _ej["canopy_v"] * delta
		var sp: Vector3 = _ej["canopy_spin"]
		canopy.basis = canopy.basis.rotated(sp.normalized(), sp.length() * delta)
		if canopy.position.y < 1.0 or t > 6.0:
			canopy.queue_free()
			_ej.erase("canopy")
	# --- wreck: burning, tumbling, falls and explodes on impact
	var wreck: Variant = _ej.get("wreck")
	if wreck != null and is_instance_valid(wreck):
		_ej["wreck_v"] += Vector3(0, -G_WRECK, 0) * delta
		_ej["wreck_v"] *= 1.0 - 0.25 * delta
		wreck.position += _ej["wreck_v"] * delta
		var wsp: Vector3 = _ej["wreck_spin"]
		wreck.basis = (wreck.basis * Basis.from_euler(wsp * delta)).orthonormalized()
		fx.spawn(wreck.position + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3)), Vector3(0, 6, 0), randf_range(0.3, 0.6), randf_range(2.0, 3.5), Fx.FIRE)
		fx.spawn(wreck.position, Vector3(0, 10, 0), randf_range(1.2, 2.2), randf_range(2.5, 4.0), Fx.SMOKE)
		if wreck.position.y < 3.0 or (chunks.collide(wreck.position.x, wreck.position.z, 4.0, wreck.position.y) != Vector2.ZERO):
			fx.explosion(wreck.position, 2.0)
			fx.add_column(Vector3(wreck.position.x, maxf(1.0, wreck.position.y), wreck.position.z), 0.6)
			Sfx.play_at("big_explode", wreck.position, 0.0)
			wreck.queue_free()
			_ej.erase("wreck")
	# --- seat phase: rocket climb with flame + smoke trail
	if t < 0.8:
		var back := -_pilot_vel.normalized()
		fx.spawn(pilot.position + back * 2.5, back * 25.0 + Vector3(randf_range(-4, 4), 0, randf_range(-4, 4)), 0.25, 2.6, Fx.FIRE)
		fx.spawn(pilot.position + back * 3.5, back * 8.0, randf_range(0.8, 1.4), randf_range(1.6, 2.6), Fx.SMOKE)
		_pilot_vel = _pilot_vel.lerp(Vector3(_pilot_vel.x * 0.5, 15.0, _pilot_vel.z * 0.5), 1.0 - exp(-delta * 2.0))
		var seat0: Node3D = _ej["seat"]
		seat0.basis = Basis(Vector3.RIGHT, sin(t * 6.0) * 0.15)
	else:
		if not _ej["seat_sep"]:
			# seat separation: the seat tumbles away, the pilot hangs free
			_ej["seat_sep"] = true
			var seat: Node3D = _ej["seat"]
			_ej.erase("seat")
			var sp_world := seat.global_transform
			pilot.remove_child(seat)
			world.add_child(seat)
			seat.global_transform = sp_world
			_ej["seat_node"] = seat
			_ej["seat_v"] = _pilot_vel * 0.6 + Vector3(randf_range(-6, 6), -4, randf_range(-6, 6))
			_pilot_stack.visible = true
			chute.visible = true
			# camera: below and to the side, looking up at the chute
			cam.override_offset = Vector3(62.0, -16.0, 48.0)
			cam.override_look = Vector3(0, 10, 0)
		# chute unfolds over 0.7 s with a small overshoot, then breathes
		var k := clampf((t - 0.8) / 0.7, 0.0, 1.0)
		var e := 1.0 + 2.70158 * pow(k - 1.0, 3.0) + 1.70158 * pow(k - 1.0, 2.0) # ease-out-back
		var w := lerpf(0.05, 1.0, e) * (1.0 + 0.03 * sin(t * 3.0))
		chute.scale = Vector3(w, lerpf(0.2, 1.0, minf(1.0, k * 1.4)), w)
		# swinging under the canopy
		pilot.basis = Basis.from_euler(Vector3(sin(t * 1.7) * 0.18 * k, t * 0.25, cos(t * 1.3) * 0.12 * k))
		_pilot_vel = _pilot_vel.lerp(Vector3(4.0, -6.0, 2.0), 1.0 - exp(-delta * 2.2 * maxf(k, 0.2)))
		var sn: Variant = _ej.get("seat_node")
		if sn != null and is_instance_valid(sn):
			_ej["seat_v"] += Vector3(0, -30.0, 0) * delta
			sn.position += _ej["seat_v"] * delta
			sn.basis = sn.basis.rotated(Vector3(1, 0.3, 0.2).normalized(), 5.0 * delta)
			if sn.position.y < 1.0 or t > 5.0:
				sn.queue_free()
				_ej.erase("seat_node")
	pilot.position += _pilot_vel * delta
	if pilot.position.y < 1.0:
		pilot.position.y = 1.0


const G_WRECK := 22.0


func missiles_max() -> int:
	return missiles.max_missiles


func missiles_left() -> int:
	return 0 if missiles.reload > 0.0 else missiles.ammo


func _on_missile() -> void:
	if state == State.PLAY:
		missiles.fire_player()


func _on_intel() -> void:
	if state == State.PLAY and _in_mission:
		state = State.PAUSE
		get_tree().paused = true
		controls.reset()
		controls.enabled = false
		intel.open(controls.touch_seen)
	elif state == State.PAUSE and intel.visible:
		intel.visible = false
		_resume()


func debug_extra() -> String:
	return "VIS %s BL %.2f T %.2f N %.1f  FX %d  BULLETS %d  PLANES %d | JET %d,%d  SPD %d  CAM %s FOV %d" % [jet.visible, cam.cockpit_blend, daynight.t, daynight.night, fx.n, combat.n, fleet.planes.size(), jet.position.x, jet.position.z, jet.speed, GameCamera.MODE_NAMES[cam.mode], cam.fov]


func _on_cam() -> void:
	cam.cycle_mode()
	Save.cam_mode = cam.mode
	Save.store()
	if menu.visible and state == State.PAUSE:
		_open_pause()
	Sfx.play("ui")


func _input(event: InputEvent) -> void:
	var tap: bool = (event is InputEventScreenTouch and event.pressed) or (event is InputEventMouseButton and event.pressed and event.device != InputEvent.DEVICE_ID_EMULATION)
	if tap and pilot != null and _eject_t < EJECT_TIME and (state == State.PLAY or state == State.OVER) and not menu.visible:
		skip_eject()


## Android back gesture / button and app switching.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_go_back()
	elif what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		# leaving the app: keep progress and pause a running battle
		Profile.flush()
		Save.store()
		if state == State.PLAY:
			if _free_flight:
				_open_free_pause()
			else:
				_open_pause()


## Back = one step back: closes overlays, pauses a battle, returns from
## screens to the title; on the title it saves and quits.
func _go_back() -> void:
	if state == State.FREECAM:
		free_cam.back()
	elif settings_ui.visible:
		settings_ui.visible = false
		_settings_closed()
	elif intel.visible:
		intel.visible = false
		_open_pause()
	elif _free_flight and physics_ui.open:
		physics_ui.open = false
	elif _free_flight and state == State.PLAY:
		_open_free_pause()
	elif _free_flight and state == State.PAUSE:
		_resume_free()
	elif state == State.PLAY:
		_open_pause()
	elif state == State.PAUSE:
		_resume()
	elif campaign_ui.visible and campaign_ui.page == "briefing":
		_open_campaign()
	elif campaign_ui.visible and campaign_ui.page == "result":
		_open_campaign()
	elif campaign_ui.visible or state == State.RESULTS or state == State.OVER:
		_to_title()
	elif menu.visible and menu.title != "TITLE_NAME":
		_to_title()
	else:
		Profile.flush()
		Save.store()
		get_tree().quit()


func _on_pause() -> void:
	if _free_flight:
		if state == State.PLAY:
			_open_free_pause()
		elif state == State.PAUSE:
			_resume_free()
		return
	if not _in_mission:
		return
	if state == State.PLAY:
		_open_pause()
	elif state == State.PAUSE:
		_resume()


## True from «До бою» (start_match) until the mission ends or is left:
## pause / resume / intel only exist inside a mission.
var _in_mission := false


func _open_pause() -> void:
	if not _in_mission:
		_to_title()
		return
	state = State.PAUSE
	get_tree().paused = true
	controls.reset()
	controls.enabled = false
	Sfx.set_engine(false, 0.0)
	menu.open("PAUSED", "", [
		["RESUME", _resume],
		["SETTINGS", _open_settings],
		["INTEL", func() -> void:
			menu.close()
			intel.open(controls.touch_seen)],
		[func() -> String: return tr("VIEW: ") + tr(GameCamera.MODE_NAMES[cam.mode]), _on_cam],
		["C_RETRY", func() -> void: start_campaign(_camp_id, 0)],
		["C_QUIT_MISSION", _quit_mission],
	])


func _open_settings() -> void:
	menu.close()
	_settings_from = "pause" if _in_mission else "title"
	settings_ui.open()


## Push the settings (Save.settings) into every system. key = the one that
## changed ("" = all).
func apply_settings(key: String) -> void:
	var st: Dictionary = Save.settings
	for k in ["speed", "boost", "turn", "bank", "cruise", "ceiling", "clearance", "crashes", "cannon", "reload", "assist", "g_tol", "bleed"]:
		jet.cfg[k] = st[k]
	controls.invert = bool(st["invert"])
	controls.stick_right = int(st.get("stick_side", 0)) == 1
	missiles.max_missiles = plane_missiles()
	missiles.reload_time = st["reload"]
	if key == "missiles" or key == "":
		missiles.ammo = missiles.max_missiles
	if key == "cannon":
		jet.ammo = float(st["cannon"])
	for k in ["speed", "boost", "turn", "bank", "cruise", "ceiling", "clearance", "cannon", "reload", "assist", "g_tol", "bleed"]:
		fleet.plane_cfg[k] = st[k]
	cam.transition = st["view_change"]
	cam.shake_mult = st["shake"]
	if key == "view" or key == "":
		cam.mode = int(st.get("view", 1)) as GameCamera.Mode
		cam._since_switch = 0.0
	daynight.cycle = false
	if key == "lang" or key == "":
		Save.apply_language()
	if key == "":
		daynight.t = world_map.time_of_day()
	jet.cfg["cruise"] = maxf(float(st["cruise"]), world_map.spawn_alt())
	fleet.plane_cfg["cruise"] = jet.cfg["cruise"]
	var camt := world_map.cloud_amount()
	var cover := lerpf(0.82, 0.5, camt) if camt > 0.0 else 1.1
	clouds.cover = cover
	clouds.set_layer(float(world_map.current().get("cloud_base", 650.0)), 500.0)
	# the GPU clouds and their shadows use the volumetric threshold
	RenderingServer.global_shader_parameter_set("cloud_cover", cover - Clouds.VOL_OFFSET if int(st.get("quality", 2)) >= 1 else cover)
	RenderingServer.global_shader_parameter_set("jet_shadow_size", float(Stacks.get_sheet("jet").w) if st["jet_shadow"] else 0.0001)
	# graphics quality: low = no sun shadows / bloom / soft effects,
	# medium = shadows + bloom, high = soft shadows, richer smoke and water
	quality = int(st.get("quality", 2))
	pv.set_quality(quality)
	clouds.set_quality(quality)
	chunks.set_shadows(quality >= 1)
	plane_shadows.enabled = quality >= 1
	Stacks.shadow_mat.set_shader_parameter("soft", 1.0 if quality >= 2 else 0.0)
	RenderingServer.global_shader_parameter_set("gfx_quality", float(quality))
	StackBatch.reflections = quality >= 1
	fx.quality = quality
	pv.set_post("bloom", float(st["glow"]) * 0.55 if quality >= 1 else 0.0)
	pv.set_post("contrast", st["contrast"])
	pv.set_post("vignette", st["vignette"])
	# (no film grain on the pixel-art maps: the tone steps turn it into a
	# crawling speckle on the flat colours)
	pv.set_post("grain", 0.0 if pixel_art else st["grain"])
	apply_art_style()
	Save.apply()
	fx.realistic_flames = int(st["flames"]) == 1
	fx.burner_mult = st["afterburner"]
	fx.spray_mult = st["spray"]
	fx.sparks_mult = st["sparks"]
	trails.visible = st["trails"]
	jet.trails = trails if st["trails"] else null
	controls.helper_buttons = st["helper_buttons"]
	show_debug = st["debug"]
	AudioServer.set_bus_mute(0, not st["sound"])
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(0.001, float(st["volume"]))))


func touch_buttons_visible() -> bool:
	match int(Save.settings.get("touch_buttons", 0)):
		1:
			return true
		2:
			return false
	return controls.touch_seen


func _resume() -> void:
	if not _in_mission:
		_to_title()
		return
	menu.close()
	controls.reset()
	controls.enabled = true
	state = State.PLAY
	get_tree().paused = false


func _on_jet_died() -> void:
	if state != State.PLAY:
		return
	if _free_flight:
		_player_respawn = 3.0
		return
	show_banner("SHOT DOWN", "", 2.0)
	radio.on_player_died()
	campaign.on_player_died()


# ------------------------------------------------------------------ free flight

## «Вільний політ» (main menu, a temporary tuning mode): the winter
## mountains, no mission, no enemies (target bots on request), the
## «ФІЗИКА» panel and the live data box. Changes made there last until
## the flight ends, unless «Застосувати для всієї гри».
func start_free_flight(site := "") -> void:
	menu.close()
	campaign_ui.close()
	campaign.stop()
	get_tree().paused = false
	_camp_id = ""
	_in_mission = false
	_free_flight = true
	_ff_paused = false
	_ff_snapshot = FlightTuning.values()
	if world_map.current()["id"] != Maps.MAIN:
		world_map.apply(Maps.index_of(Maps.MAIN))
	apply_settings("")
	match_rules.running = false
	match_rules.countdown = 0.0
	fleet.clear_bots()
	bases.clear()
	trails.clear()
	contrails.clear()
	wakes.clear()
	combat.clear()
	missiles.clear()
	kill_feed.clear()
	popups.clear()
	_clear_pilot()
	Engine.time_scale = 1.0
	_player_respawn = -1.0
	jet.pilot = tr("C_NAME_INIY")
	apply_player_plane()
	jet.autopilot = false
	border_t = 0.0
	jet.steer_home = false
	daynight.t = world_map.time_of_day()
	fleet.bound_half = world_map.half
	fleet.extra_targets = func(_t: int) -> Array: return []
	fleet.respawn_delay = [6.0, 6.0]
	fleet.spawn_point = match_rules.spawn_point
	# (over our airfield's valley, MAP_SPEC point 1, heading up it to the
	# north, 700 m above the ground)
	_ensure_airfield()
	var home := Airfield.home_for(mountains)
	var sp := Vector3(home.x, mountains.height(home.x, home.y) + 700.0, home.y)
	var heading := Vector3.FORWARD
	if site == "alpine":
		daynight.t = 0.40
		var point := Airfield.SITE + Vector2(1350, 630)
		sp = Vector3(point.x, mountains.height(point.x, point.y) + 225.0, point.y)
		heading = Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(68.0))
	elif site == "harbour":
		daynight.t = 0.4
		sp = MountainWorld.Harbour.ORIGIN + Vector3(-51, 0, 474)
		sp.y = mountains.height(sp.x, sp.z) + 145.0
		heading = Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(-31.0))
	_spawn_player(sp, sp + heading * 1000.0)
	state = State.PLAY
	controls.reset()
	controls.enabled = true
	physics_ui.scenic = site == "alpine"
	physics_ui.flying = true
	physics_ui.open = false
	physics_ui.paused = false
	physics_ui.targets = false
	physics_ui.visible = true
	if physics_ui.scenic:
		banner_time = 0.0
	else:
		show_banner(tr("FREE_FLIGHT"), tr("FF_SUB"), 2.0)


## Leaving free flight: numbers not applied for the whole game go back.
func _leave_free_flight() -> void:
	if not _free_flight:
		return
	_free_flight = false
	_ff_paused = false
	physics_ui.flying = false
	physics_ui.scenic = false
	physics_ui.open = false
	physics_ui.queue_redraw()
	if not _ff_snapshot.is_empty() and FlightTuning.values() != _ff_snapshot:
		FlightTuning.set_values(_ff_snapshot)
		_on_tuning_changed("")
	_ff_snapshot = {}


func _open_free_pause() -> void:
	state = State.PAUSE
	get_tree().paused = true
	controls.reset()
	controls.enabled = false
	physics_ui.visible = false
	Sfx.set_engine(false, 0.0)
	menu.open("FREE_FLIGHT", "", [
		["RESUME", _resume_free],
		["FF_PHYSICS", func() -> void:
			_resume_free()
			physics_ui.press("open")],
		[func() -> String: return tr("VIEW: ") + tr(GameCamera.MODE_NAMES[cam.mode]), func() -> void:
			cam.cycle_mode()
			Save.cam_mode = cam.mode
			_open_free_pause()],
		["FF_EXIT", _to_title],
	])


func _resume_free() -> void:
	menu.close()
	controls.reset()
	controls.enabled = true
	physics_ui.visible = true
	state = State.PLAY
	get_tree().paused = false


## Target bots for free flight: three slow circling planes ahead.
func _ff_targets(on: bool) -> void:
	fleet.clear_bots()
	if not on:
		return
	var f := jet.forward()
	var r := jet.right()
	for i in 3:
		var p := jet.position + f * (1400.0 + i * 500.0) + r * (i - 1) * 600.0
		p.y = maxf(p.y, (Jet.ground.height(p.x, p.z) if Jet.ground != null else 0.0) + 300.0)
		var b := fleet.spawn_bot(1, 0.2, BotBrain.DOGFIGHTER, p, jet.yaw + PI * 0.5 * (i - 1))
		var tb := TargetBrain.new(b, 1.0 if i % 2 == 0 else -1.0)
		tb._home = p
		b.brain = tb
		b.cfg["cannon"] = 0


## A number changed on the Physics panel ("" = all of them).
func _on_tuning_changed(v: String) -> void:
	if v == "" or v in ["thrust", "top_speed"]:
		for p in fleet.planes + [jet]:
			if is_instance_valid(p):
				p.refresh_physics()
	if v == "" or v == "steer_mode":
		jet._wt_w = Vector3.ZERO
		jet._wt_loop = false
		jet._wt_push = false
	if v == "" or v.begins_with("plane_") or v == "outline_light":
		FlightTuning.apply_globals()
	if v == "" or v == "stick_size" or v == "stick_full":
		controls._layout()


## A quiet flight for the tests: mission 1's world without its story
## (objectives off, no bots), the countdown skipped.
func test_sandbox() -> void:
	start_campaign("m01")
	match_rules.countdown = 0.0
	campaign.stop()
	fleet.clear_bots()
	controls.enabled = true
	jet.position.y = 3200.0
	jet.set_attitude(jet.yaw)
	jet.speed = jet.base_speed()


## Extra checks for the headless launch test (tests/run_tests.gd).
func test_hook(t: Node) -> Array:
	var errs: Array = []
	# --- bots: aces vs rookies, same flight model as the player
	test_sandbox()
	jet.invuln = 999.0
	var c0 := jet.position + Vector3(0, 0, -900)
	var aces := fleet.spawn_pair(0, 0.95, BotBrain.DOGFIGHTER, jet.position + Vector3(0, -100, -200), PI)
	var rookies := fleet.spawn_pair(1, 0.1, BotBrain.DOGFIGHTER, c0, 0.0)
	if float(aces[0].cfg["turn"]) != float(jet.cfg["turn"]) or float(rookies[0].cfg["speed"]) != float(jet.cfg["speed"]):
		errs.append("bots do not share the player's flight model")
	var low := 0
	var dmg_a := 0.0
	var dmg_r := 0.0
	# a single 25 s fight is noisy (an ace can whiff a pass): keep fighting
	# up to 100 s and judge the cumulative damage
	for attempt in 4:
		for i in 100:
			await t.get_tree().create_timer(0.25).timeout
			for b in aces + rookies:
				if b.alive and Jet.ground != null and b.position.y < Jet.ground.height(b.position.x, b.position.z) + 25.0:
					low += 1
		dmg_a = aces[0].damage_dealt + aces[1].damage_dealt
		dmg_r = rookies[0].damage_dealt + rookies[1].damage_dealt
		if dmg_a > dmg_r and dmg_a > 0.0:
			break
	print("    bots: aces dmg %.0f kills %d | rookies dmg %.0f kills %d | low %d" % [dmg_a, aces[0].kills + aces[1].kills, dmg_r, rookies[0].kills + rookies[1].kills, low])
	if dmg_a + dmg_r <= 0.0:
		errs.append("bots never hit each other")
	if dmg_a < dmg_r:
		errs.append("aces did less damage than rookies")
	if low > 12:
		errs.append("bots keep flying into the ground")
	# --- combat: lock-on + missile kill on an enemy plane straight ahead
	test_sandbox()
	fleet.process_mode = Node.PROCESS_MODE_DISABLED
	jet.invuln = 999.0
	missiles.clear()
	var tgt := fleet.spawn_bot(1, 0.1, BotBrain.DOGFIGHTER, jet.position + jet.forward3() * 320.0, jet.yaw)
	tgt.speed = jet.speed
	tgt.health = 3.0
	tgt.flares = 0 # no decoys: this checks the missile itself (flares: below)
	await t.get_tree().create_timer(1.2).timeout
	if not missiles.locked:
		errs.append("no missile lock on an enemy straight ahead (lock_t %.2f)" % missiles.lock_t)
	missiles.fire_player()
	fleet.process_mode = Node.PROCESS_MODE_INHERIT
	await t.get_tree().create_timer(3.0).timeout
	if tgt.alive:
		errs.append("locked missile did not kill the target")
	# --- enemy missile: flares released 1-2 s before impact decoy it
	test_sandbox()
	missiles.clear()
	jet.invuln = 0.0
	jet.flares = maxi(jet.flares, 3)
	jet.flares_active = 0.0
	missiles.flare_luck = 1.0
	var dc0 := missiles.decoys
	var fl0 := jet.flares
	var hp0 := jet.health
	var shooter := fleet.spawn_bot(1, 0.1, BotBrain.DOGFIGHTER, jet.position - jet.forward3() * 300.0, jet.yaw)
	missiles.fire_from(shooter, jet)
	shooter.position += Vector3(6000.0, 0.0, 0.0) # out of gun range
	var flared := false
	for i in 900:
		await t.get_tree().process_frame
		if not flared and missiles.incoming_t < 1.5:
			flared = jet.release_flares()
		if missiles.decoys > dc0:
			break
	for i in 60:
		await t.get_tree().process_frame
	missiles.flare_luck = -1.0
	if missiles.decoys <= dc0 or jet.flares != fl0 - 1:
		errs.append("flares did not decoy the missile (decoys %d, flares %d -> %d)" % [missiles.decoys - dc0, fl0, jet.flares])
	if jet.health < hp0:
		errs.append("a decoyed missile still hit the plane")
	missiles.clear()
	# --- INTEL pauses, tap outside resumes
	test_sandbox()
	_on_intel()
	await t.get_tree().process_frame
	if not (intel.visible and get_tree().paused):
		errs.append("INTEL did not open paused")
	var ev := InputEventScreenTouch.new()
	ev.position = Vector2(4, 4)
	ev.pressed = true
	Input.parse_input_event(ev)
	await t.get_tree().process_frame
	await t.get_tree().process_frame
	if intel.visible or get_tree().paused:
		errs.append("tap outside INTEL did not resume")
	# --- settings apply live (and defaults match the spec)
	var d := SettingsScreen.defaults()
	if d["speed"] != 130.0 or d["cruise"] != 220.0 or d["missiles"] != 6.0 or d["glow"] != 0.6 or d["contrast"] != 0.05 or d["invert"] != false:
		errs.append("settings defaults differ from the spec")
	settings_ui.set_value("speed", 150.0)
	if float(jet.cfg["speed"]) != 150.0:
		errs.append("speed setting not applied")
	settings_ui.set_value("invert", true)
	if not controls.invert:
		errs.append("invert up / down not applied")
	settings_ui.set_value("speed", 200.0)
	settings_ui.reset_to_defaults()
	if float(jet.cfg["speed"]) != float(d["speed"]) or controls.invert or Save.settings.size() < d.size():
		errs.append("reset to defaults did not restore settings")
	# the player's settings page: one controls switch (invert), no aim rows
	settings_ui.debug_page = false
	var pk: Array = []
	for r in settings_ui.page_rows():
		pk.append(r[1])
	if pk != ["lang", "quality", "volume", "music", "stick_side", "invert", "vibration"]:
		errs.append("player settings page shows %s" % [pk])
	settings_ui.debug_page = true
	if settings_ui.page_rows().size() < 25:
		errs.append("debug settings page is missing tuning rows")
	settings_ui.debug_page = false
	# cockpit view: camera locks into the canopy, jet hidden
	test_sandbox()
	jet.invuln = 999.0
	cam.mode = GameCamera.Mode.COCKPIT
	cam._since_switch = 0.0
	await t.get_tree().create_timer(2.5).timeout
	if jet.visible or cam.cockpit_blend < 0.9:
		errs.append("cockpit view did not engage (blend %.2f, jet visible %s alive %s y %.0f state %d)" % [cam.cockpit_blend, jet.visible, jet.alive, jet.position.y, state])
	# 3D cockpit: rendered, small HUD combiner in the upper middle, panel
	# below the centre, the stick follows the input
	var hs: Array = cockpit3d.hud_screen()
	var hr: Rect2 = hs[0]
	if not cockpit3d.active or cockpit3d._body.mesh == null or cockpit3d._body.mesh.get_surface_count() == 0:
		errs.append("3D cockpit not active / no geometry")
	elif hr.size.x <= 0.0 or hr.size.x > pv.low.x * 0.2 or absf(hr.get_center().x - pv.low.x * 0.5) > 4.0:
		errs.append("HUD combiner wrong size / place (%s of %s; roll %.2f look %s home %s)" % [hr, pv.low, jet.roll, cam.look, jet.steer_home])
	elif cockpit3d.lip_y() < pv.low.y * 0.55:
		errs.append("glareshield too high (%.0f of %d)" % [cockpit3d.lip_y(), pv.low.y])
	controls.debug_look = Vector2(0, 0)
	jet.stick_override = Vector2(1, 0)
	await t.get_tree().create_timer(0.2).timeout
	if absf(cockpit3d._stick.rotation.z) < 0.05:
		errs.append("cockpit stick does not follow the input")
	jet.stick_override = Vector2.INF
	controls.debug_look = Vector2.INF
	cam.mode = GameCamera.Mode.CHASE
	var pcm := Music.render("battle")
	var mpeak := 0
	for i in range(0, pcm.size(), 64):
		mpeak = maxi(mpeak, absi(pcm.decode_s16(i)))
	if pcm.size() < Music.RATE * 2 * 8 or mpeak < 3000:
		errs.append("music did not render (%d bytes, peak %d)" % [pcm.size(), mpeak])
	# flight sound loops are clean (no clipping, seamless) and follow the
	# plane: engine + burner at full throttle
	var wait := 0
	while not Sfx.loops_ready and wait < 60:
		await t.get_tree().process_frame
		wait += 1
	for ln in SoundScape.LOOPS:
		var ws: AudioStreamWAV = Sfx.streams.get(ln)
		if ws == null:
			errs.append("sound loop %s missing" % ln)
			continue
		var dd := ws.data
		var lpk := 0
		for i in range(0, dd.size(), 8):
			lpk = maxi(lpk, absi(dd.decode_s16(i)))
		var seam := absi(dd.decode_s16(0) - dd.decode_s16(dd.size() - 2))
		if lpk < 1500 or lpk > 32000 or seam > 9000:
			errs.append("sound loop %s: peak %d, seam jump %d" % [ln, lpk, seam])
	controls.throttle = 1.0
	await t.get_tree().create_timer(0.8).timeout
	if not sound._p["eng_rumble"].playing or not sound._p["burner"].playing or not sound._p["wind"].playing:
		errs.append("engine / afterburner / wind sound not playing at full throttle")
	controls.throttle = Jet.THR_MIL
	# graphics quality: low turns the sun shadows off, high back on
	settings_ui.set_value("quality", 0)
	if chunks.shadows or quality != 0:
		errs.append("low quality did not switch shadows off")
	settings_ui.set_value("quality", 2)
	# --- a crash is fatal: the pilot ejects (close-up), the mission fails
	test_sandbox()
	jet.invuln = 0.0
	jet.position.y = Jet.ground.height(jet.position.x, jet.position.z) + float(jet.cfg["clearance"]) - 1.0
	await t.get_tree().process_frame
	await t.get_tree().process_frame
	if jet.alive or pilot == null or cam.override == null:
		errs.append("hitting the ground should kill and eject the pilot (alive %s, pilot %s)" % [jet.alive, pilot != null])
	await t.get_tree().create_timer(2.2).timeout
	if not _ej.has("chute") or not _ej["chute"].visible or _ej["chute"].scale.x < 0.9:
		errs.append("parachute did not open")
	if not _ej.get("seat_sep", false):
		errs.append("ejection seat did not separate")
	test_sandbox()
	jet.crash()
	skip_eject()
	if _eject_t < EJECT_TIME:
		errs.append("tap should skip the ejection")
	test_sandbox()
	if pilot != null or cam.override != null:
		errs.append("pilot close-up not cleared on restart")
	# --- flight physics: energy, G, stall, class differences
	test_sandbox()
	fleet.process_mode = Node.PROCESS_MODE_DISABLED
	jet.position = Vector3(0, 3500, 0)
	jet.set_attitude(0.0)
	jet.speed = jet.base_speed()
	jet.invuln = 99.0
	controls.reset()
	jet.stick_override = Vector2(1, 0) # full stick to the side: hard level turn
	var v0 := jet.speed
	var gmax := 0.0
	for i in 240:
		await t.get_tree().physics_frame
		gmax = maxf(gmax, jet.g_load)
	if gmax < 3.5:
		errs.append("a full-stick turn should pull hard (%.1f G)" % gmax)
	if jet.speed > v0 - 8.0:
		errs.append("a hard turn should bleed speed (%.0f -> %.0f)" % [v0, jet.speed])
	if jet.gloc > 0.46:
		errs.append("grey-out must never become a full blackout")
	# dive gains speed, climb loses it
	jet.stick_override = Vector2.ZERO
	jet.position.y = 3500.0
	jet.set_attitude(0.0, -0.8)
	var vd := jet.speed
	for i in 90:
		await t.get_tree().physics_frame
	if jet.speed <= vd:
		errs.append("diving should gain speed (%.0f -> %.0f)" % [vd, jet.speed])
	jet.position.y = 3500.0
	jet.set_attitude(0.0, 1.2)
	var vc := jet.speed
	for i in 90:
		await t.get_tree().physics_frame
	if jet.speed >= vc:
		errs.append("climbing should lose speed (%.0f -> %.0f)" % [vc, jet.speed])
	# too slow to hold the height = stall
	jet.position.y = 3500.0
	jet.set_attitude(0.0, 0.3)
	jet.speed = float(jet.phys["vs"]) * 0.6
	jet.stick_override = Vector2(0, 0.5)
	var stalled := false
	for i in 40:
		await t.get_tree().physics_frame
		stalled = stalled or jet.stalling
	if not stalled:
		errs.append("flying below stall speed should stall")
	jet.stick_override = Vector2.INF
	fleet.process_mode = Node.PROCESS_MODE_INHERIT
	# --- leaving the battle area turns the plane back
	test_sandbox()
	jet.position = Vector3(world_map.half + 700.0, 3200.0, 0.0)
	jet.set_attitude(-PI * 0.5) # flying +X, away from the area
	jet.invuln = 99.0
	await t.get_tree().create_timer(0.3).timeout
	if not jet.steer_home:
		errs.append("leaving the battle area did not turn the plane back")
	var off0 := absf(wrapf(jet.yaw - atan2(jet.position.x, jet.position.z), -PI, PI))
	await t.get_tree().create_timer(6.0).timeout
	var off1 := absf(wrapf(jet.yaw - atan2(jet.position.x, jet.position.z), -PI, PI))
	if off1 > off0 - 0.6:
		errs.append("plane not turning home (%.2f -> %.2f rad)" % [off0, off1])
	# --- Android back: pause / resume a mission, step back from screens
	test_sandbox()
	_go_back()
	var paused_ok := state == State.PAUSE
	_go_back()
	if not paused_ok or state != State.PLAY:
		errs.append("back gesture should pause and resume a mission")
	_to_title()
	_open_hangar()
	if not (campaign_ui.visible and campaign_ui.page == "hangar"):
		errs.append("HANGAR does not open Ліда's hangar")
	_go_back()
	if campaign_ui.visible or state != State.TITLE or not menu.visible:
		errs.append("back from the hangar should return to the title")
	return errs
