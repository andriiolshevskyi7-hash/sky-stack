extends Node
## Headless test suite (run in CI):
##   godot --headless res://tests/test_runner.tscn
## Exits with code 0 when everything passes, 1 otherwise.

var failures := 0
var passes := 0


func check(cond: bool, msg: String) -> void:
	if cond:
		passes += 1
		print("  ok   ", msg)
	else:
		failures += 1
		printerr("  FAIL ", msg)


func _ready() -> void:
	print("== Sky Stack tests ==")
	await get_tree().process_frame
	if OS.get_cmdline_user_args().has("--flight-only"):
		# quick tuning loop: only the flight feel checks
		var main: Node = load("res://main.tscn").instantiate()
		get_tree().root.add_child(main)
		await get_tree().process_frame
		if not OS.get_cmdline_user_args().has("--wt-only"):
			await test_flight_feel(main)
		await test_flight_wt(main)
		await test_fixes(main)
		print("== %d passed, %d failed ==" % [passes, failures])
		get_tree().quit(1 if failures > 0 else 0)
		return
	if OS.get_cmdline_user_args().has("--hook-only"):
		# quick loop: the game's own in-battle checks (Main.test_hook)
		var hm: Node = load("res://main.tscn").instantiate()
		get_tree().root.add_child(hm)
		get_tree().root.size = Vector2i(1344, 648)
		await _frames(3)
		var herrs: Array = await hm.test_hook(self)
		check(herrs.is_empty(), "in-game checks %s" % [herrs])
		print("== %d passed, %d failed ==" % [passes, failures])
		get_tree().quit(1 if failures > 0 else 0)
		return
	if OS.get_cmdline_user_args().has("--fixes-only"):
		# quick loop: the five fixes after the first phone test
		var fm: Node = load("res://main.tscn").instantiate()
		get_tree().root.add_child(fm)
		await get_tree().process_frame
		get_tree().root.size = Vector2i(1344, 648)
		await _frames(2)
		await test_fixes(fm)
		print("== %d passed, %d failed ==" % [passes, failures])
		get_tree().quit(1 if failures > 0 else 0)
		return
	if OS.get_cmdline_user_args().has("--radio-only"):
		# quick loop: the radio and the dialogue texts (stage 3)
		var rm: Node = load("res://main.tscn").instantiate()
		get_tree().root.add_child(rm)
		await get_tree().process_frame
		get_tree().root.size = Vector2i(1344, 648)
		await _frames(2)
		await test_radio(rm)
		await test_campaign_run(rm)
		print("== %d passed, %d failed ==" % [passes, failures])
		get_tree().quit(1 if failures > 0 else 0)
		return
	if OS.get_cmdline_user_args().has("--menu-only"):
		# quick loop: the main menu never starts a flight by itself
		var mm: Node = load("res://main.tscn").instantiate()
		get_tree().root.add_child(mm)
		await get_tree().process_frame
		get_tree().root.size = Vector2i(1344, 648)
		await _frames(2)
		await test_menu_flow(mm)
		await test_free_flight(mm)
		await test_free_cam(mm)
		print("== %d passed, %d failed ==" % [passes, failures])
		get_tree().quit(1 if failures > 0 else 0)
		return
	test_scripts_compile()
	test_locale()
	test_stacks()
	test_pixel_view()
	test_winter()
	test_campaign()
	await test_launch()
	print("== %d passed, %d failed ==" % [passes, failures])
	if failures == 0:
		print("ALL TESTS PASSED")
	get_tree().quit(1 if failures > 0 else 0)


## Winter Front: the mountain heightmap and the voxel propeller fighter.
func test_winter() -> void:
	print("[winter]")
	check(Maps.LIST.size() == 3 and Maps.index_of("winter") == 0 and Maps.index_of("coast") == 1 and Maps.index_of("valdmark") == 2, "the maps: winter front, frozen coast, Valdmark")
	# the coast map: the same mountains, the sea on the left 30%
	var cm := MountainWorld.new()
	cm._seed = 11
	cm.coast_x = float(Maps.LIST[Maps.index_of("coast")]["coast_x"])
	cm._load_or_make_heightmap()
	var half := float(Maps.LIST[Maps.index_of("coast")]["half"])
	var wet := 0
	var wet_left := 0
	var n_left := 0
	for k in 4000:
		var p := Vector2(randf_range(-half, half), randf_range(-half, half))
		var w := cm.is_water(p.x, p.y) and cm.height_raw(p.x, p.y) < MountainWorld.WATER_Y - 40.0
		if p.x < -half + half * 2.0 * 0.3:
			n_left += 1
			if w:
				wet_left += 1
		elif w:
			wet += 1
	check(float(wet_left) / n_left > 0.7 and wet < 4000 * 0.04, "coast map: the left 30%% is sea (%.0f%% wet), the rest land (%d wet points)" % [100.0 * wet_left / n_left, wet])
	var bsc := Bases.new()
	bsc.build_ground(cm, 11)
	var dry_c := true
	for u in bsc.ground.units:
		if cm.height_raw(u.xf.origin.x, u.xf.origin.z) < MountainWorld.WATER_Y + 3.0:
			dry_c = false
	for i in 200:
		for u in bsc.ground.units:
			if u.convoy:
				bsc.ground._drive(u, 1.0)
				if cm.height_raw(u.xf.origin.x, u.xf.origin.z) < MountainWorld.WATER_Y:
					dry_c = false
	check(dry_c and bsc.ground.units.size() > 40, "coast map: the ground war and its convoys stay on land")
	bsc.free()
	cm.free()
	var mw := MountainWorld.new()
	mw._seed = 3
	mw._load_or_make_heightmap()
	var hi := 0.0
	var lo := 1e9
	for k in 3000:
		var p := Vector2(randf_range(-9000, 9000), randf_range(-9000, 9000))
		var h := mw.height(p.x, p.y)
		hi = maxf(hi, h)
		lo = minf(lo, h)
	check(hi > 2000.0 and hi < 6000.0, "mountains rise to %.0f" % hi)
	check(lo >= MountainWorld.WATER_Y, "ground never below the water (%.0f)" % lo)
	var g := mw.valley_point(0.0, mw.river_c(0.0))
	check(mw.height(g.x, g.y) < 400.0, "the valley is low (%.0f)" % mw.height(g.x, g.y))
	# ground war in the valley
	for uk: String in VoxelUnit.KINDS:
		var ums := VoxelUnit.meshes(uk)
		var ut := VoxelUnit.triangles(uk)
		var ul := VoxelUnit.triangles(uk, true)
		check(ums.size() == VoxelUnit.PARTS and ut > 3000 and ut < 60000 and ul < ut / 3, "unit %s: %d / %d triangles" % [uk, ut, ul])
	check(VoxelUnit.triangles("tank_m") > 3 and VoxelUnit.meshes("tank_m")[VoxelUnit.TURRET].surface_get_array_len(0) > 300, "the tank has a turret of its own")
	var bs := Bases.new()
	bs.build_ground(mw, 3)
	var gf := bs.ground
	var per := [0, 0]
	var kinds := {}
	var dry := true
	for u in gf.units:
		per[u.team] += 1
		kinds[u.uk] = true
		if u.xf.origin.y < MountainWorld.WATER_Y + 3.0:
			dry = false
	check(per[0] >= 24 and per[1] >= 24, "both sides field a ground force (%d / %d units)" % [per[0], per[1]])
	check(kinds.size() == VoxelUnit.KINDS.size(), "every unit type is on the field (%s)" % str(kinds.keys()))
	check(dry, "no unit stands in water")
	var nbox := [0, 0]
	var npit := [0, 0]
	for u in gf.units:
		if u.uk == "pillbox" and u.front:
			nbox[u.team] += 1
		if u.uk == "aa":
			npit[u.team] += 1
	check(nbox[0] >= 2 and nbox[1] >= 2 and npit[0] >= 4 and npit[1] >= 4, "pillboxes on the front, AA cannon in trench pits (%s / %s)" % [str(nbox), str(npit)])
	check(not VoxelUnit.KINDS.has("infantry") and GroundForces.GUNS.has("aa") and GroundForces.GUNS.has("pillbox"), "trenches and pillboxes replace the infantry, both shoot at planes")
	check(bs.structures.size() == gf.units.size() and bs.has_ground(), "ground units are base structures (targets, minimap, score)")
	check(bs.centers[0].z > 0.0 and bs.centers[1].z < 0.0, "each side's depot is on its own half")
	check(bs.radar_up(0) and bs.radar_up(1), "no radar on the winter front: the minimap is not RADAR DOWN")
	var cv: GroundForces.Unit = null
	var jp: GroundForces.Unit = null
	for u in gf.units:
		if u.convoy and cv == null:
			cv = u
		if u.uk == "jeep" and u.team == 1 and not u.convoy:
			jp = u
	var cp0 := cv.xf.origin
	for i in 60:
		gf._drive(cv, 0.1)
	check(cv.xf.origin.distance_to(cp0) > 40.0, "the convoy drives along the road")
	check(bs.hit_test(jp.pos, 0, 100.0, null) and not jp.active, "a jeep is shot up by a blue plane")
	check(not bs.hit_test(jp.pos, 1, 100.0, null), "own units are safe from friendly fire")
	check(bs.kind_name(Bases.HOWITZER) == "HOWITZER" and Bases.HP.size() == Bases.KIND_NAMES.size(), "unit kinds have names and hit points")
	bs.clear()
	check(gf.units.is_empty() and bs.structures.is_empty(), "the ground war is cleared between matches")
	bs.free()
	mw.free()
	var ms: Array = VoxelPlane.meshes("bf109")
	check(ms.size() == VoxelPlane.PARTS, "voxel Bf 109 has %d parts" % ms.size())
	for vk: String in VoxelPlane.KINDS:
		var vms: Array = VoxelPlane.meshes(vk)
		var vt := 0
		for m: ArrayMesh in vms:
			vt += m.surface_get_array_len(0) / 3
		check(vms.size() == VoxelPlane.PARTS and vt > 20000 and vt < 260000, "voxel %s: %d parts, %d triangles" % [vk, vms.size(), vt])
		check(VoxelPlane.hinges[vk].size() == 4, "%s: ailerons, elevators and rudder have hinges" % vk)
	check(VoxelPlane.props("pe8").size() == 4 and VoxelPlane.props("il2").size() == 1, "the bomber has four propellers")
	check(VoxelPlane.kind_for(0, 8) == "il2", "attackers fly the Il-2")
	var tris := 0
	for m: ArrayMesh in ms:
		tris += m.surface_get_array_len(0) / 3
	check(tris > 10000 and tris < 200000, "voxel fighter: %d triangles" % tris)
	check(VoxelPlane.kind_for_team(0) == "bf109" and VoxelPlane.kind_for_team(1) == "yak9", "Luftwaffe flies the Bf 109, the VVS the Yak-9")
	var vm := VoxelModel.new().setup(1)
	vm.animate(Basis.IDENTITY, 0.016)
	vm.animate(Basis(Vector3.FORWARD, 0.05), 0.016)
	check(vm.parts.size() == VoxelPlane.PARTS and vm.parts[VoxelPlane.AIL_L].transform != Transform3D.IDENTITY, "control surfaces move when the plane rolls")
	vm.free()


## Every script must compile, even ones nothing loads yet.
## Story campaign: the data is complete and consistent, missions open one
## after another, Дід's rating follows the stats and the story overrides.
func test_campaign() -> void:
	print("[campaign]")
	var errs := Campaign.validate()
	check(errs.is_empty(), "campaign data is valid %s" % [errs])
	var ids := Campaign.mission_ids()
	check(ids.size() == 19 and Campaign.acts().size() == 5, "5 acts, 19 missions (%d)" % ids.size())
	var nums: Array = []
	for id: String in ids:
		nums.append(int(Campaign.mission(id).get("num", 0)))
	check(nums == range(1, 20), "missions numbered 1..19 in story order")
	check(Campaign.mission("m01")["missiles"] == "rockets" and Campaign.mission("m02")["missiles"] == "rockets" and Campaign.mission("m03")["missiles"] == "homing", "rockets in missions 1-2, Albatros homing missiles from mission 3")
	var keep: Variant = Profile.data.get("campaign", {}).duplicate(true)
	Profile.data["campaign"] = {"done": {}, "best": {}}
	check(Campaign.is_unlocked("m01") and not Campaign.is_unlocked("m02") and Campaign.current_id() == "m01", "only mission 1 is open at the start")
	Campaign.record("m01", 5)
	check(Campaign.is_unlocked("m02") and Campaign.current_id() == "m02" and Campaign.best("m01") == 5, "finishing a mission opens the next one")
	check(not Campaign.record("m01", 3) and Campaign.best("m01") == 5 and Campaign.record("m01", 8), "the best rating is kept")
	Profile.data["campaign"] = keep
	var m := {"par_time": 600}
	var good := Campaign.rate(m, {"time": 400, "par": 600, "hull": 1.0, "shots": 200, "hits": 80, "bonus_done": 2, "bonus_total": 2})
	var bad := Campaign.rate(m, {"time": 1300, "par": 600, "hull": 0.1, "shots": 300, "hits": 6, "bonus_done": 0, "bonus_total": 2})
	check(int(good["rating"]) == 10 and int(bad["rating"]) <= 2, "rating follows time, hull, accuracy and bonus (%d / %d)" % [good["rating"], bad["rating"]])
	var st := {"time": 1300, "par": 600, "hull": 0.1, "shots": 300, "hits": 6, "bonus_done": 0, "bonus_total": 2}
	check(int(Campaign.rate(Campaign.mission("m04"), st)["rating"]) >= 6 and int(Campaign.rate(Campaign.mission("m18"), st)["rating"]) >= 9, "story minimums: mission 4 >= 6, mission 18 >= 9")
	check(int(Campaign.rate(Campaign.mission("m19"), st)["rating"]) == 10 and int(Campaign.rate(Campaign.mission("m08"), st)["rating"]) == 0, "mission 19 always 10, mission 8 without a rating")
	var lazy := {"time": 300, "par": 540, "hull": 1.0, "shots": 0, "hits": 0, "bonus_done": 2, "bonus_total": 2}
	var lz := Campaign.rate(Campaign.mission("m03"), lazy)
	check(float(lz["parts"]["acc"]) == 0.0 and int(lz["rating"]) < 10, "combat mission without firing: accuracy counts as 0 (rating %d)" % int(lz["rating"]))
	check(float(Campaign.rate(Campaign.mission("m01"), lazy)["parts"]["acc"]) < 0.0, "the training patrol leaves accuracy out")
	var all_keys := true
	for r in range(1, 11):
		for v in 2:
			var k := Campaign.comment_key(r, v)
			all_keys = all_keys and TranslationServer.translate(k) != k
	check(all_keys, "Дід has two comments for every rating 1..10")


## A campaign mission in the running game: briefing opens, the mission
## starts, its objectives complete (or the player is shot down) and the
## result screen shows with the progress saved.
func test_campaign_run(main: Node) -> void:
	print("[campaign run]")
	var keep: Variant = Profile.data.get("campaign", {}).duplicate(true)
	var map_keep: int = main.world_map.index
	Profile.data["campaign"] = {"done": {"m01": true, "m02": true, "m03": true}, "best": {}}
	main._open_campaign()
	check(main.campaign_ui.visible and main.campaign_ui.page == "campaign", "campaign screen opens")
	main._open_briefing("m04")
	# (every mission flies on the main map, Valdmark, until stage 3 moves
	# their places; the mission still names its old small map)
	check(main.campaign_ui.page == "briefing" and main.world_map.index == Campaign.map_index(Campaign.mission("m04")) and main.world_map.current()["id"] == Maps.MAIN, "briefing loads the mission's map (the main map, Valdmark)")
	main.start_campaign("m04")
	await get_tree().process_frame
	var cr: CampaignRun = main.campaign
	check(main.state == main.State.PLAY and main.match_rules.mode == Match.CAMPAIGN and cr.active, "mission 4 starts")
	check(main._summer and main.mountains.forest.painted and main.pv.style_h == 720, "campaign uses painted Valdmark")
	check(cr.objs.size() == 1 and int(cr.objs[0]["need"]) >= 4, "its objective: the enemy convoy (%d vehicles)" % (int(cr.objs[0]["need"]) if not cr.objs.is_empty() else 0))
	var allies := 0
	for j: Jet in main.fleet.planes:
		if j.team == 0 and not j.is_player:
			allies += 1
	check(allies == 2, "Дід and Пельмень fly with you (%d)" % allies)
	if not cr.objs.is_empty():
		for u in cr.objs[0]["set"]:
			u.take_damage(9999.0, main.jet)
	main.jet.health = main.jet.max_health
	# (the end waits for the radio's story lines too)
	await _wait_until(func() -> bool: return main.campaign_ui.visible and main.campaign_ui.page == "result", 20.0)
	check(main.campaign_ui.visible and main.campaign_ui.page == "result" and Campaign.is_done("m04"), "convoy destroyed: mission done, result shown")
	var res: Dictionary = main.campaign_ui.info.get("res", {})
	check(int(res.get("rating", 0)) >= 6 and Campaign.is_unlocked("m05"), "Дід's rating %d (story minimum 6), mission 5 opens" % int(res.get("rating", 0)))
	main.start_campaign("m05")
	await get_tree().create_timer(3.4).timeout
	main.jet.damage(9999.0)
	await _wait_until(func() -> bool: return main.campaign_ui.page == "result", 20.0)
	res = main.campaign_ui.info.get("res", {})
	check(main.campaign_ui.page == "result" and not res.get("ok", true) and res.get("reason", "") == "C_FAIL_CRASHED" and not Campaign.is_done("m05"), "shot down: mission failed, can retry")
	Profile.data["campaign"] = keep
	Profile.save()
	main.world_map.apply(map_keep)
	main._to_title()


## Stick flying relative to the screen (config/flight_tuning.cfg) and the
## chase camera, the three cases from the phone video: full stick to the
## side = a steady hard turn (no roll, no height lost); banked right, stick
## down-right = down and right (no negative G, no flip); a small move and
## let go = a gentle turn, then level without a wobble. The plane stays in
## frame a third of the screen wide, below the reticle; in a dive the
## horizon stays on screen.
var _turned := 0.0
var _last_yaw := 0.0


func _fly(j: Jet, stick: Vector2, sec: float, log: Dictionary) -> void:
	j.stick_override = stick
	var n := int(sec * 60.0)
	for i in n:
		await get_tree().physics_frame
		_turned += wrapf(_last_yaw - j.yaw, -PI, PI) # + = to the right
		_last_yaw = j.yaw
		log["bank_max"] = maxf(log.get("bank_max", 0.0), absf(j.roll))
		log["g_min"] = minf(log.get("g_min", 9.0), j.g_load)
		log["g_max"] = maxf(log.get("g_max", -9.0), j.g_load)


func _level(j: Jet) -> void:
	j.position = Vector3(0, 3500, 0)
	j.set_attitude(0.0)
	j.speed = j.base_speed()
	j._roll_rate = 0.0
	j._n = 1.0
	j._alt_hold = NAN
	j._sp_wv = 0.0
	j._wt_w = Vector3.ZERO
	j._wt_loop = false
	j._wt_push = false
	_turned = 0.0
	_last_yaw = j.yaw


func test_flight_feel(main: Node) -> void:
	print("[flight feel: classic steering]")
	var mode0 := FlightTuning.steer_mode
	FlightTuning.steer_mode = 0
	main.test_sandbox()
	main.fleet.process_mode = Node.PROCESS_MODE_DISABLED
	var j: Jet = main.jet
	j.invuln = 999.0
	var cam: GameCamera = main.cam
	cam.mode = GameCamera.Mode.CHASE
	# 1. full stick to the side for 3 s: ~85 deg bank, no roll, the height holds, speed bleeds
	_level(j)
	var lg := {}
	var y0 := j.position.y
	var v0 := j.speed
	await _fly(j, Vector2(1, 0), 3.0, lg)
	var t1 := rad_to_deg(_turned)
	var b1 := rad_to_deg(absf(j.bank_angle()))
	var dv1 := (v0 - j.speed) * 3.6
	print("    1) full right 3 s: bank %.0f deg (max %.0f), turned %.0f deg (%.0f deg/s at the end), height %+.1f m, speed %.0f -> %.0f km/h (-%.0f), G max %.1f" % [b1, rad_to_deg(lg["bank_max"]), t1, rad_to_deg(absf(j.turn_rate)), j.position.y - y0, v0 * 3.6, j.speed * 3.6, dv1, lg["g_max"]])
	check(b1 > 80.0 and b1 < 90.0 and lg["bank_max"] < deg_to_rad(91.0), "1) full side: bank ~85 deg (%.0f), no roll (max %.0f)" % [b1, rad_to_deg(lg["bank_max"])])
	check(absf(j.position.y - y0) < 10.0, "1) the turn holds the height (%+.1f m)" % (j.position.y - y0))
	check(dv1 >= 45.0 and dv1 <= 60.0, "1) a hard turn costs 45-60 km/h in 3 s (-%.0f)" % dv1)
	check(t1 > 30.0, "1) the bank turns the plane by itself (%.0f deg in 3 s)" % t1)
	# 2. let go from 85 deg: level in 2.5-3 s, never across zero
	j.stick_override = Vector2.ZERO
	var t_lvl := -1.0
	var over := 0.0
	var sgn := signf(j.bank_angle())
	var marks := []
	for i in 300:
		await get_tree().physics_frame
		var bk := j.bank_angle()
		over = maxf(over, -bk * sgn)
		if i % 30 == 29:
			marks.append("%.0f" % rad_to_deg(absf(bk)))
		if t_lvl < 0.0 and absf(bk) < deg_to_rad(2.0):
			t_lvl = (i + 1) / 60.0
	print("    2) let go from 85 deg: level (<2 deg) in %.2f s, every 0.5 s: %s, past zero %.1f deg" % [t_lvl, ", ".join(marks), rad_to_deg(over)])
	check(t_lvl >= 2.3 and t_lvl <= 3.3, "2) let go: wings level in 2.5-3 s (%.2f s)" % t_lvl)
	check(over < deg_to_rad(1.0), "2) let go: never across zero (%.1f deg)" % rad_to_deg(over))
	# 3. centre to the edge in 2 s: the bank follows the finger in proportion
	_level(j)
	var ramp := []
	var mono := true
	var prev_b := 0.0
	for i in 120:
		j.stick_override = Vector2(FlightTuning.axis((i + 1) / 120.0), 0)
		await get_tree().physics_frame
		var bk := absf(j.bank_angle())
		if bk < prev_b - 0.002:
			mono = false
		prev_b = bk
		if i % 30 == 29:
			ramp.append("%.0f" % rad_to_deg(bk))
	_level(j)
	await _fly(j, Vector2(FlightTuning.axis(0.5), 0), 2.5, {})
	var half_b := rad_to_deg(absf(j.bank_angle()))
	print("    3) centre -> edge in 2 s: bank every 0.5 s %s deg; half stroke held: %.0f deg" % [", ".join(ramp), half_b])
	check(mono, "3) the bank grows with the finger, never backs off")
	check(half_b >= 25.0 and half_b <= 30.0, "3) half stroke = 25-30 deg bank (%.0f)" % half_b)
	# 4. up for 1 s: the nose comes up smoothly onto its angle in about a second, speed drops
	_level(j)
	var v4 := j.speed
	var p_at := []
	var jerk := 0.0
	var prev_p := j.pitch
	var prev_w := 0.0
	for i in 60:
		j.stick_override = Vector2(0, 1)
		await get_tree().physics_frame
		if i % 6 == 5:
			# the nose's speed over 0.1 s windows, and how fast it changes
			var w := (j.pitch - prev_p) * 10.0
			jerk = maxf(jerk, absf(w - prev_w) * 10.0)
			prev_w = w
			prev_p = j.pitch
		if i % 15 == 14:
			p_at.append("%.0f" % rad_to_deg(j.pitch))
	var c1 := rad_to_deg(j.pitch)
	var y4 := j.position.y
	j.stick_override = Vector2.ZERO
	await get_tree().create_timer(1.0).timeout
	var carry := j.position.y - y4
	print("    4) up 1 s: path every 0.25 s %s deg (target %.0f), nose accel max %.0f deg/s2, speed %.0f -> %.0f km/h; let go: climbs on %+.0f m in 1 s" % [", ".join(p_at), FlightTuning.climb_deg, rad_to_deg(jerk), v4 * 3.6, j.speed * 3.6, carry])
	check(c1 > FlightTuning.climb_deg * 0.8, "4) up: the nose is on its climb angle in about a second (%.0f of %.0f deg)" % [c1, FlightTuning.climb_deg])
	check(rad_to_deg(jerk) <= FlightTuning.pitch_accel_deg * 1.6, "4) up: smooth, no jerk (%.0f deg/s2)" % rad_to_deg(jerk))
	check(j.speed < v4, "4) the climb costs speed")
	check(carry > 3.0, "4) let go: the climb carries on a moment (%+.0f m)" % carry)
	# 5. down for 3 s: a dive, speed builds
	_level(j)
	var v5 := j.speed
	var lg5 := {}
	await _fly(j, Vector2(0, -1), 3.0, lg5)
	print("    5) down 3 s: path %+.0f deg, speed %.0f -> %.0f km/h, G min %.1f" % [rad_to_deg(j.pitch), v5 * 3.6, j.speed * 3.6, lg5["g_min"]])
	check(j.pitch < deg_to_rad(-50.0) and j.speed > v5, "5) down: a dive (%+.0f deg), faster (%.0f km/h)" % [rad_to_deg(j.pitch), j.speed * 3.6])
	# let go in the dive: the auto-level only rolls the wings, the dive goes on
	var v5b := j.speed
	var p5b := j.pitch
	var lg5b := {}
	await _fly(j, Vector2.ZERO, 2.0, lg5b)
	var v5c := j.speed
	print("    5) let go in the dive: speed %.0f -> %.0f km/h in 2 s, G max %.1f, path %+.0f -> %+.0f deg" % [v5b * 3.6, v5c * 3.6, lg5b["g_max"], rad_to_deg(p5b), rad_to_deg(j.pitch)])
	check(v5c > v5b and lg5b["g_max"] < 3.0 and absf(j.pitch - p5b) < deg_to_rad(5.0), "5) let go in a dive: the dive goes on (%+.0f -> %+.0f deg), no pull-out, only the nose's own swing stops (G max %.1f)" % [rad_to_deg(p5b), rad_to_deg(j.pitch), lg5b["g_max"]])
	# 6. camera: a level horizon at 85 deg bank; in a -60 deg dive it looks down with the nose
	_level(j)
	cam.snap_behind(j)
	await _fly(j, Vector2(1, 0), 3.0, {})
	var cb := cam.global_transform.basis
	var hz_tilt := rad_to_deg(asin(clampf(cb.x.y, -1.0, 1.0)))
	print("    6) bank %.0f deg: horizon tilt on screen %.1f deg" % [rad_to_deg(absf(j.bank_angle())), hz_tilt])
	check(absf(hz_tilt) < 1.0, "6) at 85 deg bank the horizon stays level (%.1f deg)" % hz_tilt)
	_level(j)
	cam.snap_behind(j)
	await _fly(j, Vector2(0, -1), 2.5, {})
	var cf := -cam.global_transform.basis.z
	var cam_pitch := rad_to_deg(asin(clampf(cf.y, -1.0, 1.0)))
	print("    6) dive %.0f deg: the camera looks %.0f deg" % [rad_to_deg(j.pitch), cam_pitch])
	check(j.pitch < deg_to_rad(-55.0) and absf(cam_pitch - rad_to_deg(j.pitch)) < 10.0, "6) dive: the camera looks down with the nose (%.0f vs %.0f deg)" % [cam_pitch, rad_to_deg(j.pitch)])
	# 7. full left -> full right: across in 1-1.5 s, no jerk
	_level(j)
	await _fly(j, Vector2(-1, 0), 2.5, {})
	var b_from := rad_to_deg(j.bank_angle())
	var t_x := -1.0
	var acc_max := 0.0
	var pr := j._roll_rate
	for i in 180:
		j.stick_override = Vector2(1, 0)
		await get_tree().physics_frame
		if i % 6 == 5:
			acc_max = maxf(acc_max, absf(j._roll_rate - pr) * 10.0)
			pr = j._roll_rate
		if t_x < 0.0 and j.bank_angle() > deg_to_rad(75.0):
			t_x = (i + 1) / 60.0
	print("    7) full left (%.0f deg) -> full right: past +75 deg in %.2f s, roll accel max %.0f deg/s2" % [b_from, t_x, rad_to_deg(acc_max)])
	check(t_x > 0.9 and t_x <= 1.7, "7) left -> right in 1-1.5 s (%.2f s)" % t_x)
	check(rad_to_deg(acc_max) <= FlightTuning.roll_accel_deg * 1.35 * 1.05, "7) no jerk: the roll speeds up and slows down smoothly (%.0f deg/s2)" % rad_to_deg(acc_max))
	j.stick_override = Vector2.ZERO
	_level(j)
	# camera: the plane in frame, about a third of the screen wide
	cam.snap_behind(j)
	await _frames(2)
	var out_at := ""
	for st: Vector2 in [Vector2(1, 0), Vector2(0.71, 0.71), Vector2(-0.71, -0.71), Vector2(0, -1)]:
		j.stick_override = st
		for i in 90:
			await get_tree().physics_frame
			var sp := cam.unproject_position(j.position)
			var vs := Vector2(main.pv.low)
			if out_at == "" and (cam.is_position_behind(j.position) or not Rect2(vs * 0.05, vs * 0.9).has_point(sp)):
				out_at = "stick %s, frame %d at %s of %s" % [st, i, sp, vs]
		# back up to the test height: a teleport, so the camera jumps with it
		j.position.y = 3500.0
		cam.snap_behind(j)
	check(out_at == "", "hard turns, climbs and dives: the plane never leaves the frame %s" % out_at)
	j.stick_override = Vector2.ZERO
	j.position.y = 3500.0
	await get_tree().create_timer(3.0).timeout
	var half: float = j.span_units() * 0.5
	var r := j.orient.x
	var w := absf(cam.unproject_position(j.position + r * half).x - cam.unproject_position(j.position - r * half).x) / float(main.pv.low.x)
	var py := cam.unproject_position(j.position).y / float(main.pv.low.y)
	print("    camera: wingspan %.2f of the screen width, the plane at %.2f of the height" % [w, py])
	check(w > 0.22 and w < 0.29, "the plane is about a quarter of the screen wide (%.2f)" % w)
	check(py > 0.68 and py < 0.78, "the plane sits below the centre, ~73%% down (%.2f)" % py)
	# the screen centre (the reticle in level flight) is the guns' point ahead of the nose, clear above the plane
	var ret := cam.unproject_position(j.position + j.forward3() * Combat.CONVERGE)
	var ctr := Vector2(main.pv.low) * 0.5
	var top := cam.unproject_position(j.position + j.orient.y * 4.0)
	check(ret.distance_to(ctr) < main.pv.low.y * 0.03 and ctr.y < top.y - main.pv.low.y * 0.05, "level flight: the screen centre is the guns' point ahead of the nose, clear above the plane (%s vs %s)" % [ret, ctr])
	check(cam.global_position.distance_to(j.position) > j.span_units() * 0.8, "the camera stays outside the plane")
	j.position.y = Jet.ground.height(j.position.x, j.position.z) + 30.0
	await get_tree().create_timer(0.3).timeout
	var gy := Jet.ground.height(cam.global_position.x, cam.global_position.z)
	check(cam.global_position.y > gy, "the camera stays above the ground")
	j.stick_override = Vector2.INF
	main.fleet.process_mode = Node.PROCESS_MODE_INHERIT
	FlightTuning.steer_mode = mode0
	main._to_title()


## The stick at a clock angle (0 = up, 90 = right, 180 = down), length m.
func _clock(deg: float, m: float = 1.0) -> Vector2:
	return Vector2(sin(deg_to_rad(deg)), cos(deg_to_rad(deg))) * m


## WT steering (FlightTuning.steer_mode 1): the stick's direction is where
## the cockpit's top turns to and pulls.
func test_flight_wt(main: Node) -> void:
	print("[flight feel: WT steering]")
	var mode0 := FlightTuning.steer_mode
	FlightTuning.steer_mode = 1
	main.test_sandbox()
	main.fleet.process_mode = Node.PROCESS_MODE_DISABLED
	var j: Jet = main.jet
	j.invuln = 999.0
	var cam: GameCamera = main.cam
	cam.mode = GameCamera.Mode.CHASE
	# A) right on the edge for 3 s: bank 85-90, a turn, the height holds
	_level(j)
	cam.snap_behind(j)
	var lg := {}
	var y0 := j.position.y
	var v0 := j.speed
	await _fly(j, _clock(90.0), 3.0, lg)
	var bA := rad_to_deg(j.bank_angle())
	var cb := cam.global_transform.basis
	var hz := rad_to_deg(asin(clampf(cb.x.y, -1.0, 1.0)))
	print("    A) right edge 3 s: bank %.0f deg (max %.0f), turned %.0f deg (%.0f deg/s at the end), height %+.1f m, speed %.0f -> %.0f km/h, G max %.1f, horizon tilt %.1f" % [bA, rad_to_deg(lg["bank_max"]), rad_to_deg(_turned), rad_to_deg(absf(j.turn_rate)), j.position.y - y0, v0 * 3.6, j.speed * 3.6, lg["g_max"], hz])
	check(bA >= 84.0 and bA <= 91.0, "WT A) right: bank 85-90 deg (%.0f)" % bA)
	check(rad_to_deg(_turned) > 40.0, "WT A) right: turns right (%.0f deg in 3 s)" % rad_to_deg(_turned))
	check(absf(j.position.y - y0) < 15.0, "WT A) right: the height holds (%+.1f m)" % (j.position.y - y0))
	check(absf(hz) < 1.0, "WT A) the horizon stays level (%.1f deg)" % hz)
	# B) from the right edge, slide the finger round to down-right in 1 s:
	# the bank grows to ~130-135, the nose goes down and right, no roll-over
	var ramp := []
	var b_max := 0.0
	var mono := true
	var prev_b := deg_to_rad(bA)
	var yaw0 := j.yaw
	var p0 := j.pitch
	for i in 150:
		var a := 90.0 + 45.0 * minf(1.0, (i + 1) / 60.0)
		j.stick_override = _clock(a)
		await get_tree().physics_frame
		var bk := j.bank_angle()
		b_max = maxf(b_max, absf(bk))
		if bk < prev_b - 0.01 and i < 90:
			mono = false
		prev_b = bk
		if i % 30 == 29:
			ramp.append("%.0f" % rad_to_deg(bk))
	var bB := rad_to_deg(j.bank_angle())
	var turnB := rad_to_deg(wrapf(yaw0 - j.yaw, -PI, PI))
	print("    B) right -> down-right in 1 s: bank every 0.5 s %s deg (max %.0f); nose %+.0f -> %+.0f deg, heading %+.0f deg right" % [", ".join(ramp), rad_to_deg(b_max), rad_to_deg(p0), rad_to_deg(j.pitch), turnB])
	check(bB >= 125.0 and bB <= 140.0 and rad_to_deg(b_max) < 145.0, "WT B) down-right: bank ~130-135 (%.0f, max %.0f), no barrel roll" % [bB, rad_to_deg(b_max)])
	check(mono, "WT B) the bank grows smoothly as the finger goes round")
	check(j.pitch < p0 - deg_to_rad(8.0) and turnB > 10.0, "WT B) the nose goes down and right (%+.0f deg, %+.0f deg)" % [rad_to_deg(j.pitch), turnB])
	# D) let go half on the back: wings level in 2.5-3 s, smoothly
	j.stick_override = Vector2.ZERO
	var t_lvl := -1.0
	var over := 0.0
	var sgn := signf(j.bank_angle())
	var marks := []
	var lgD := {}
	for i in 360:
		await get_tree().physics_frame
		var bk := j.bank_angle()
		lgD["g_max"] = maxf(lgD.get("g_max", 0.0), j.g_load)
		over = maxf(over, -bk * sgn)
		if i % 30 == 29:
			marks.append("%.0f" % rad_to_deg(absf(bk)))
		if t_lvl < 0.0 and absf(bk) < deg_to_rad(2.0):
			t_lvl = (i + 1) / 60.0
	print("    D) let go at %.0f deg (half on the back): level (<2 deg) in %.2f s, every 0.5 s: %s; past zero %.1f deg; G max %.1f; nose %+.0f deg after 6 s" % [bB, t_lvl, ", ".join(marks), rad_to_deg(over), lgD["g_max"], rad_to_deg(j.pitch)])
	check(t_lvl >= 2.3 and t_lvl <= 3.2, "WT D) let go half inverted: wings level in 2.5-3 s (%.2f s)" % t_lvl)
	check(over < deg_to_rad(1.5), "WT D) no overshoot past level (%.1f deg)" % rad_to_deg(over))
	# C) up on the edge, held: a full loop
	_level(j)
	cam.snap_behind(j)
	var yawC := j.yaw
	var yC := j.position.y
	var vC := j.speed
	var top_inv := false
	var t_loop := -1.0
	var v_min := j.speed
	var y_max := j.position.y
	var stage := 0
	var out_at := ""
	for i in 1500:
		j.stick_override = _clock(0.0)
		await get_tree().physics_frame
		v_min = minf(v_min, j.speed)
		y_max = maxf(y_max, j.position.y)
		var fy := j.forward3().y
		if stage == 0 and fy > 0.95:
			stage = 1
		elif stage == 1 and j.orient.y.y < -0.8:
			stage = 2
			top_inv = true
		elif stage == 2 and fy < -0.9:
			stage = 3
		elif stage == 3 and fy > -0.05 and j.orient.y.y > 0.9:
			stage = 4
			t_loop = (i + 1) / 60.0
			break
		var sp := cam.unproject_position(j.position)
		var vs := Vector2(main.pv.low)
		if out_at == "" and (cam.is_position_behind(j.position) or not Rect2(vs * 0.03, vs * 0.94).has_point(sp)):
			out_at = "frame %d at %s" % [i, sp]
	var dyaw := rad_to_deg(absf(wrapf(j.yaw - yawC, -PI, PI)))
	print("    C) up held: loop stage %d, done in %.1f s, over the top inverted %s, heading off by %.0f deg, top %+.0f m, speed %.0f -> min %.0f -> %.0f km/h" % [stage, t_loop, top_inv, dyaw, y_max - yC, vC * 3.6, v_min * 3.6, j.speed * 3.6])
	check(stage == 4 and top_inv and dyaw < 15.0, "WT C) up held: a full loop (stage %d, %.1f s, heading off %.0f deg)" % [stage, t_loop, dyaw])
	check(out_at == "", "WT C) the plane stays in frame through the loop %s" % out_at)
	# C2) up held on and on: loops until too slow, then the nose falls
	# through and it flies on (never hangs on the propeller)
	var slow_t := 0.0
	var slow_max := 0.0
	for i in 2400:
		j.stick_override = _clock(0.0)
		await get_tree().physics_frame
		if j.speed * 3.6 < 120.0:
			slow_t += 1.0 / 60.0
			slow_max = maxf(slow_max, slow_t)
		else:
			slow_t = 0.0
	print("    C2) up held 40 s more: longest time under 120 km/h %.1f s, speed now %.0f km/h" % [slow_max, j.speed * 3.6])
	check(slow_max < 4.0 and j.alive, "WT C2) held up for long: never hangs slow (%.1f s under 120 km/h)" % slow_max)
	# B2) down-right held long: a descending spiral, never stuck vertical
	_level(j)
	var lgB := {}
	await _fly(j, _clock(135.0), 8.0, lgB)
	var p_min := j.pitch
	var hd := 0.0
	var ly := j.yaw
	for i in 120:
		await get_tree().physics_frame
		p_min = minf(p_min, j.pitch)
		hd += wrapf(ly - j.yaw, -PI, PI)
		ly = j.yaw
	print("    B2) down-right 10 s: nose %+.0f deg (steepest %+.0f in the last 2 s), heading turns %.0f deg/s to the right, speed %.0f km/h" % [rad_to_deg(j.pitch), rad_to_deg(p_min), rad_to_deg(hd) / 2.0, j.speed * 3.6])
	check(p_min > -deg_to_rad(FlightTuning.wt_dive_max_deg + 8.0) and hd > deg_to_rad(20.0), "WT B2) down-right held: a descending spiral to the right (%+.0f deg, %.0f deg/s), not a vertical lock" % [rad_to_deg(p_min), rad_to_deg(hd) / 2.0])
	# E) straight down from level: the nose goes down, no roll
	_level(j)
	var lgE := {}
	await _fly(j, _clock(180.0), 2.5, lgE)
	print("    E) down 2.5 s: nose %+.0f deg, bank max %.0f deg, G min %.1f" % [rad_to_deg(j.pitch), rad_to_deg(lgE["bank_max"]), lgE["g_min"]])
	check(j.pitch < deg_to_rad(-30.0) and lgE["bank_max"] < deg_to_rad(10.0), "WT E) down: the nose goes down without rolling over (%+.0f deg, bank max %.0f)" % [rad_to_deg(j.pitch), rad_to_deg(lgE["bank_max"])])
	# F) up-right: ~45 bank, a climbing turn; half way out pulls softer
	_level(j)
	await _fly(j, _clock(45.0), 2.0, {})
	var bF := rad_to_deg(j.bank_angle())
	print("    F) up-right 2 s: bank %.0f deg, nose %+.0f deg, turned %.0f deg" % [bF, rad_to_deg(j.pitch), rad_to_deg(_turned)])
	check(bF > 38.0 and bF < 52.0 and j.pitch > deg_to_rad(10.0) and _turned > deg_to_rad(10.0), "WT F) up-right: ~45 deg bank, climbing turn right (%.0f deg)" % bF)
	_level(j)
	await _fly(j, _clock(90.0, 0.5), 3.0, {})
	var r_half := rad_to_deg(absf(j.turn_rate))
	_level(j)
	await _fly(j, _clock(90.0, 1.0), 3.0, {})
	var r_full := rad_to_deg(absf(j.turn_rate))
	print("    F) right half / full: turn %.1f / %.1f deg/s" % [r_half, r_full])
	check(r_half < r_full * 0.75 and r_half > 2.0, "WT F) how far the stick is = how hard it pulls (%.1f vs %.1f deg/s)" % [r_half, r_full])
	j.stick_override = Vector2.INF
	_level(j)
	main.fleet.process_mode = Node.PROCESS_MODE_INHERIT
	FlightTuning.steer_mode = mode0
	main._to_title()


func test_scripts_compile() -> void:
	print("[scripts]")
	var bad: Array = []
	var n := 0
	for dir in ["res://scripts/", "res://tests/"]:
		for f in DirAccess.get_files_at(dir):
			if not f.ends_with(".gd"):
				continue
			n += 1
			var sc: GDScript = load(dir + f)
			if sc == null or not sc.can_instantiate():
				bad.append(f)
	check(bad.is_empty() and n > 30, "all %d scripts compile %s" % [n, bad])


## English + Ukrainian: translations load, every Ukrainian string keeps the
## same placeholders as its key, and the UI font has all the glyphs.
func test_locale() -> void:
	print("[locale]")
	var prev := TranslationServer.get_locale()
	var keys := PackedStringArray()
	var en := {} # key -> English text (the placeholders' reference)
	var bad_rows: Array = [] # a comma outside quotes splits a row
	var f := FileAccess.open("res://locale/strings.csv", FileAccess.READ)
	var have_csv := f != null
	if have_csv:
		f.get_csv_line()
		while not f.eof_reached():
			var row := f.get_csv_line()
			if row.size() >= 3 and row[0] != "":
				keys.append(row[0])
				en[row[0]] = row[1]
			if row.size() > 1 and row.size() != 3:
				bad_rows.append(row[0])
	TranslationServer.set_locale("uk")
	var missing := 0
	var bad_fmt: Array = []
	var font := ThemeDB.fallback_font
	var no_glyph := 0
	for k in keys:
		var u := String(TranslationServer.translate(k))
		if u == k and k.to_upper() != k.to_lower():
			missing += 1
		for ph in ["%d", "%02d", "%07d", "%s", "%.1f"]:
			if String(en.get(k, k)).count(ph) != u.count(ph):
				bad_fmt.append(k)
		for i in u.length():
			if u[i] != " " and not font.has_char(u.unicode_at(i)):
				no_glyph += 1
	check(bad_rows.is_empty(), "every strings.csv row has key, en, uk %s" % [bad_rows])
	check(String(TranslationServer.translate("PLAY")) == "ГРАТИ", "Ukrainian translation loaded (PLAY -> %s)" % TranslationServer.translate("PLAY"))
	check(missing < 12, "Ukrainian covers the keys (%d of %d untranslated)" % [missing, keys.size()])
	check(bad_fmt.is_empty(), "placeholders match in every translation %s" % [bad_fmt])
	check(no_glyph == 0, "UI font has every Ukrainian glyph (%d missing)" % no_glyph)
	TranslationServer.set_locale("en")
	check(String(TranslationServer.translate("PLAY")) == "PLAY", "English is the fallback")
	TranslationServer.set_locale(prev)


func test_stacks() -> void:
	print("[stacks]")
	for n in ["jet", "enemy_jet", "drone", "bomber", "car", "tree", "lamp", "antenna", "cloud"]:
		check(Stacks.sheets.has(n), "sheet '%s' generated" % n)
	var jet = Stacks.get_sheet("jet")
	check(jet.uv_rects.size() == jet.n * jet.v, "jet uv rects = slices*variants")
	check(Stacks.atlas_size.x == 1024 and Stacks.atlas_size.y >= 256, "atlas size %s" % Stacks.atlas_size)
	var m := Stacks.make_stack_mesh("car")
	check(m.get_surface_count() == 1 or DisplayServer.get_name() == "headless", "stack mesh built")
	var mb := MeshBuf.new()
	mb.add_stack(Stacks.get_sheet("tree"), 1, Vector3(5, 0, 5), 0.3, 1.0, Color.WHITE)
	check(mb.quad_count() == Stacks.get_sheet("tree").n, "one quad per slice")
	# atlas rects must not overlap (main atlas and plane atlas separately)
	for atl in 2:
		var size: Vector2i = Stacks.atlas_size if atl == 0 else Stacks.PLANE_ATLAS
		var rects: Array[Rect2i] = []
		for k in Stacks.sheets:
			var sh = Stacks.sheets[k]
			if sh.atlas != atl:
				continue
			for vi in sh.v:
				for s in sh.n:
					rects.append(Rect2i(sh.cell(s, vi), Vector2i(sh.w, sh.h)))
		var overlap := false
		for i in rects.size():
			if not Rect2i(Vector2i.ZERO, size).encloses(rects[i]):
				overlap = true
			for j in range(i + 1, rects.size()):
				if rects[i].intersects(rects[j]):
					overlap = true
		check(not overlap and not rects.is_empty(), "%s atlas cells inside and non-overlapping (%d cells)" % [["main", "plane"][atl], rects.size()])
	check(Stacks.sheets.has("plane_wren") and Stacks.get_sheet("plane_maul").n == PlaneArt.D, "12 plane sheets, %d slices each" % PlaneArt.D)
	check(Stacks.plane_palette_tex.get_height() == Planes.SKINS.size() * 3 and Stacks.plane_palette_tex.get_width() == PlaneArt.MATS, "plane palette: a row per skin and class")
	# every plane: art exists, mirror-symmetric paint, glowing nozzle, canopy
	var pa := PlaneArt.new()
	var art_ok := true
	for pi in Planes.LIST.size():
		if not PlaneArt.ART.has(Planes.LIST[pi]["id"]):
			art_ok = false
			continue
		pa.build(pi)
		var n_glow := 0
		var n_glass := 0
		var asym := 0
		var vox := 0
		for z in PlaneArt.D:
			for y in PlaneArt.W:
				for x in PlaneArt.W / 2:
					var a := pa.get_mat(x, y, z)
					var b := pa.get_mat(PlaneArt.W - 1 - x, y, z)
					if a != 0:
						vox += 1
					if (a == 0) != (b == 0):
						asym += 1
					if a == PlaneArt.GLOW or b == PlaneArt.GLOW:
						n_glow += 1
					if a == PlaneArt.GLASS or b == PlaneArt.GLASS:
						n_glass += 1
		if n_glow == 0 or n_glass == 0 or asym > 0 or vox < 600:
			art_ok = false
			print("  plane %s: glow %d glass %d asym %d vox %d" % [Planes.LIST[pi]["id"], n_glow, n_glass, asym, vox])
	check(art_ok, "all planes: symmetric voxel art with canopy glass and glowing nozzles")
	check(Stacks.jet_shadow_tex != null and Stacks.cloud_tex != null, "shadow/cloud textures")


func test_pixel_view() -> void:
	print("[pixel view]")
	# the map's own pixel height: the nearest whole scale (PIX button)
	check(PixelView.compute_target(Vector2i(2992, 1344), 450, 720)[1].y == 448 and PixelView.compute_target(Vector2i(2992, 1344), 340, 720)[1].y == 336, "pixel height 448 / 336 on a 1344 px screen")
	check(PixelView.compute_target(Vector2i(2244, 1008), 450, 720)[1].y == 504 and PixelView.compute_target(Vector2i(2244, 1008), 340, 720)[1].y == 336, "pixel height 504 / 336 on a 1008 px screen (both were 336)")
	var r: Array = PixelView.compute(Vector2i(2992, 1344))
	check(r[0] == 4 and r[1] == Vector2i(748, 336), "Pixel 9 Pro XL 2992x1344 -> 748x336 @4x (got %s)" % [r])
	var hd: Array = PixelView.compute(Vector2i(2992, 1344), PixelView.QUALITY_MAX_H[2])
	check(hd[0] == 2 and hd[1] == Vector2i(1496, 672), "HD voxel on the Pixel 9 Pro XL -> 1496x672 @2x (got %s)" % [hd])
	var md: Array = PixelView.compute(Vector2i(2992, 1344), PixelView.QUALITY_MAX_H[1])
	check(md[0] == 3 and md[1].y == 448, "medium quality -> 448 px @3x (got %s)" % [md])
	for sz in [Vector2i(1920, 1080), Vector2i(2400, 1080), Vector2i(1280, 720), Vector2i(1344, 648), Vector2i(3200, 1440), Vector2i(800, 480)]:
		r = PixelView.compute(sz)
		var low: Vector2i = r[1]
		var ok: bool = (low.y <= 400 or r[0] == 1) and low.y >= 280 and low.x * r[0] >= sz.x and low.x * r[0] - sz.x < r[0] and low.y * r[0] <= sz.y
		check(ok, "%s -> %s @%dx" % [sz, low, r[0]])


func _touch(pos: Vector2, pressed: bool, index: int = 0) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = index
	ev.position = pos
	ev.pressed = pressed
	Input.parse_input_event(ev)


func _drag(pos: Vector2, index: int = 0) -> void:
	var ev := InputEventScreenDrag.new()
	ev.index = index
	ev.position = pos
	Input.parse_input_event(ev)


## Real time until cond() holds (or sec run out).
func _wait_until(cond: Callable, sec: float) -> void:
	var t0 := Time.get_ticks_msec()
	while not cond.call() and Time.get_ticks_msec() - t0 < int(sec * 1000.0):
		await get_tree().process_frame


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


## The main menu is on screen and no battle runs (nothing flies, no pause).
func _on_title(main: Node) -> bool:
	return main.state == main.State.TITLE and main.menu.visible and main.menu.title == "TITLE_NAME" \
		and not main.match_rules.running and not main._in_mission and not main.controls.enabled \
		and not get_tree().paused and not main.settings_ui.visible and not main.campaign_ui.visible


## Tap a campaign screen button by its label (after the slide-in).
func _tap_cui(main: Node, label: String) -> bool:
	await _frames(40)
	var cui: CampaignUI = main.campaign_ui
	cui.queue_redraw()
	await _frames(2)
	for b in cui._buttons:
		if b[1] == label:
			var c: Vector2 = (b[0] as Rect2).get_center() + Vector2(0, UI.slide(cui._t, cui.s))
			_touch(c, true)
			await _frames(2)
			_touch(c, false)
			await _frames(4)
			return true
	return false


## Tap a main menu button by its label.
func _tap_menu(main: Node, label: String) -> bool:
	for i in main.menu.items.size():
		if str(main.menu.items[i][0]) == label or (label == "C_CAMPAIGN" and str(main.menu.items[i][0]) == "C_CONTINUE"):
			var c: Vector2 = main.menu.button_center(i)
			_touch(c, true)
			await _frames(2)
			_touch(c, false)
			await _frames(4)
			return true
	return false


## Every way back out of the main menu's screens lands on the main menu;
## only the briefing's «До бою» starts a flight.
func test_menu_flow(main: Node) -> void:
	print("[menu flow]")
	check(_on_title(main), "start: the main menu, no battle")
	# main menu -> settings -> DONE -> main menu
	check(await _tap_menu(main, "SETTINGS"), "main menu has SETTINGS")
	check(main.settings_ui.visible and not main.menu.visible, "SETTINGS opens the settings")
	var su: SettingsScreen = main.settings_ui
	su._layout()
	var done_c: Vector2 = su._done.get_center()
	_touch(done_c, true)
	await _frames(2)
	_touch(done_c, false)
	await _frames(30)
	check(_on_title(main), "settings -> DONE: back on the main menu, no battle (state %d, running %s)" % [main.state, main.match_rules.running])
	# settings -> Android back -> main menu
	await _tap_menu(main, "SETTINGS")
	main._go_back()
	await _frames(30)
	check(_on_title(main), "settings -> back gesture: the main menu, no battle")
	# the pause / intel / resume inputs do nothing on the main menu
	main._on_pause()
	main._on_intel()
	main._resume()
	main._open_pause()
	await _frames(20)
	check(_on_title(main), "pause / resume / intel on the main menu: still the main menu, no battle")
	# hangar -> back
	check(await _tap_menu(main, "HANGAR"), "main menu has HANGAR")
	check(main.campaign_ui.visible and main.campaign_ui.page == "hangar", "HANGAR opens Ліда's hangar")
	check(await _tap_cui(main, "C_BACK"), "the hangar has a back button")
	await _frames(20)
	check(_on_title(main), "hangar -> back: the main menu, no battle")
	# campaign -> back
	await _tap_menu(main, "C_CAMPAIGN")
	check(main.campaign_ui.visible and main.campaign_ui.page == "campaign" and not main._in_mission, "CAMPAIGN opens the campaign screen, no battle")
	check(await _tap_cui(main, "C_BACK"), "the campaign screen has a back button")
	await _frames(20)
	check(_on_title(main), "campaign -> back: the main menu, no battle")
	# campaign -> briefing -> back -> campaign -> back gesture -> title
	await _tap_menu(main, "C_CAMPAIGN")
	main._open_briefing("m01")
	await _frames(4)
	check(main.campaign_ui.page == "briefing" and not main._in_mission and not main.match_rules.running, "the briefing alone starts no battle")
	check(await _tap_cui(main, "C_BACK"), "the briefing has a back button")
	await _frames(10)
	check(main.campaign_ui.page == "campaign" and not main._in_mission, "briefing -> back: the campaign screen, no battle")
	main._go_back()
	await _frames(20)
	check(_on_title(main), "campaign -> back gesture: the main menu, no battle")
	# only «До бою» starts the mission
	await _tap_menu(main, "C_CAMPAIGN")
	main._open_briefing("m01")
	await _frames(4)
	check(await _tap_cui(main, "C_TO_BATTLE"), "the briefing has «До бою»")
	await _frames(4)
	check(main._in_mission and main.state == main.State.PLAY and main.match_rules.running, "«До бою» starts the mission")
	# in a mission: pause -> settings -> DONE -> back in the pause
	main._open_pause()
	await _frames(2)
	await _tap_menu(main, "SETTINGS")
	check(main.settings_ui.visible, "pause -> SETTINGS opens the settings")
	_touch(done_c, true)
	await _frames(2)
	_touch(done_c, false)
	await _frames(10)
	check(main.state == main.State.PAUSE and main.menu.visible and main.menu.title == "PAUSED" and main._in_mission, "settings from the pause -> DONE: back in the pause")
	# leave the mission -> campaign screen -> title
	main._quit_mission()
	await _frames(4)
	check(not main._in_mission and not main.match_rules.running and main.campaign_ui.page == "campaign", "leaving the mission: the campaign screen, no battle")
	main._to_title()
	await _frames(10)
	check(_on_title(main), "back on the main menu")


func _tap_at(p: Vector2, index: int = 0) -> void:
	_touch(p, true, index)
	await _frames(2)
	_touch(p, false, index)
	await _frames(3)


## «Вільний політ»: a flight with no mission, the live Physics panel.
## The developer free camera (stage 0.5 of the map work): the hidden menu
## (hold the title), flying through the ground, the MAP_SPEC grid readout,
## teleports to the key points, time of day, back to the main menu.
# Measure the horizontal run of the middle 24 m of the bank profile.
func _bank_run(world: MountainWorld, x: float, z: float, side: int) -> float:
	var level := world.water_level(x)
	var start := -1
	for d in range(-800, 1200, 4):
		var rise := world.height(x, z + d * side) - level
		if rise < 4.0:
			start = d
		elif rise >= 28.0 and start >= 0:
			return float(d - start)
	return 0.0


func test_free_cam(main: Node) -> void:
	print("[free cam]")
	var g := Vector2(37.5, 81.25)
	var w := MapGrid.to_world(g, 12000.0)
	check(w.is_equal_approx(Vector2(-3000.0, 7500.0)) and MapGrid.to_grid(w.x, w.y, 12000.0).is_equal_approx(g), "MAP_SPEC grid <-> world: x east, y south from the north-west corner")
	var pts := MapGrid.points()
	var inside := true
	for p: Dictionary in pts:
		var v: Vector2 = p["grid"]
		inside = inside and v.x >= 0.0 and v.x <= 100.0 and v.y >= 0.0 and v.y <= 100.0
	check(pts.size() == 21 and inside and pts[0]["id"] == "airfield" and pts[0]["grid"] == Vector2(62, 84), "the 18 MAP_SPEC key points load (21 marks), all on the grid")
	main._to_title()
	await _frames(4)
	var tc: Vector2 = main.menu.title_rect().get_center()
	_touch(tc, true)
	await get_tree().create_timer(0.5).timeout
	check(main.menu.title == "TITLE_NAME", "a short hold on the title does nothing")
	await get_tree().create_timer(1.0).timeout
	_touch(tc, false)
	await _frames(2)
	check(main.menu.title == "DEV_TITLE", "holding the title opens the hidden developer menu (debug build)")
	check(await _tap_menu(main, "DEV_ALPINE"), "developer menu starts the alpine approach")
	await _frames(8)
	check(main.jet.alive and main._free_flight and main._summer, "alpine approach starts in daylight")
	check(main.airfield._groves.visible and main.pv.style_h == 720, "airfield loads the painted trees and HD view")
	check(main.airfield.plane.summer_gear.visible and not main.airfield.plane.parts[0].visible, "rounded summer plane replaces parked voxels")
	check(main.physics_ui.compact() and main.physics_ui.blocked().is_empty(), "scenic flight leaves the view clear")
	main._open_free_pause()
	await _frames(3)
	check(await _tap_menu(main, "FF_PHYSICS"), "scenic pause opens flight tuning")
	check(main.physics_ui.open and not main.physics_ui.compact(), "tuning restores the detailed instruments")
	main._to_title()
	await _frames(3)
	check(main._summer and main.airfield._groves.visible, "title keeps the summer field")
	check(main.airfield.plane.summer_gear.visible and not main.airfield.plane.parts[0].visible, "title shows the touring plane")
	main._open_dev_menu()
	await _frames(3)
	check(await _tap_menu(main, "DEV_HANGAR"), "developer menu opens the hangar view")
	await _frames(5)
	check(main.free_cam.ui_hidden and main.airfield.plane.summer_gear.visible, "hangar starts with a clean summer view")
	main._leave_free_cam()
	await _frames(3)
	main._open_dev_menu()
	await _frames(3)
	check(await _tap_menu(main, "DEV_HARBOUR"), "developer menu starts a harbour flight")
	await _frames(8)
	check(main.jet.alive and main._free_flight and main.mountains.is_water(main.jet.position.x, main.jet.position.z), "harbour flight starts safely over water")
	main._to_title()
	await _frames(3)
	main._open_dev_menu()
	await _frames(3)
	check(await _tap_menu(main, "DEV_FREECAM"), "the developer menu has FREE CAMERA")
	await _frames(4)
	var fc: FreeCam = main.free_cam
	check(main.state == main.State.FREECAM and fc.active and not main.hud.visible and not main.menu.visible and not main.controls.enabled, "FREE CAMERA: the free camera, no HUD, no flight controls")
	check(main.world_map.current()["id"] == "valdmark" and main.world_map.half == 32000.0 and main.mountains.valdmark, "FREE CAMERA: the campaign's big map, 64 x 64 km")
	_check_valdmark(main.mountains)
	# the bridges (BridgeKit from the sheet): across the water, whole units
	var br: Bridges = main.bridges
	var spans_ok := br != null and br.built and br.sites.size() == 4
	var spans := []
	if spans_ok:
		for i in br.sites.size():
			var s: Dictionary = br.sites[i]
			spans.append(int(s["span"]))
			var deck := br.deck_point(i)
			var surface := br.mw.height(deck.x, deck.z)
			var base: Node3D = s["node"]
			check(is_equal_approx(surface, base.position.y) and br.mw.is_water(deck.x, deck.z),
				"bridge %d stands at the rendered water level" % i)
			if i < 3:
				check(surface < MountainWorld.WATER_Y and deck.y < 75.0,
					"fixed bridge %d crosses a lowered river at floodplain height" % i)
				for side in [-1, 1]:
					var run := _bank_run(br.mw, deck.x, deck.z, side)
					var gentle := 0.0
					for offset in range(400, 961, 80):
						gentle = maxf(gentle, _bank_run(br.mw, deck.x + offset, deck.z, side))
					check(run > 0.0 and run < 45.0 and gentle > 55.0,
						"bridge %d bank %d has a cliff and a gentle reach (%.0f / %.0f m)" % [i, side, run, gentle])
					var end := base.transform * Vector3(side * float(s["len"]) * 0.5, 0, 0)
					var bank := br.mw.height(end.x, end.z)
					check(absf(deck.y - bank) < 6.0, "bridge %d meets bank %d within six metres (%.1f)" % [i, side, bank])
			else:
				check(is_equal_approx(surface, MountainWorld.WATER_Y), "pontoon retains its original waterline")
			# (the river's necks: ~500 m at the bridges, ~600 m the pontoon)
			var lim := Vector2(420, 760) if i == 3 else Vector2(350, 650)
			spans_ok = spans_ok and float(s["span"]) > lim.x and float(s["span"]) < lim.y and float(s["len"]) > float(s["span"])
	check(spans_ok, "the three bridges and the pontoon cross the river (water %s m), each longer than its water" % [spans])
	if br != null and br.sites.size() > 1:
		br.set_ruined(1, true)
		var swapped := br.is_ruined(1) and not br.is_ruined(0)
		br.set_ruined(1, false)
		check(swapped and not br.is_ruined(1), "a bridge swaps to its ruined model and back (missions 5-6)")
	main._set_season({"season":"winter"})
	fc.teleport(Vector2(34,58))
	await _frames(3)
	check(not main._summer and main.mountains.forest.painted and not main.pixel_art, "winter stays painted at the harbour")
	main._set_season({})
	for q in 3:
		main.pv.set_quality(q)
		check(main.pv.low.y == mini(roundi(main.get_viewport().get_visible_rect().size.y),PixelView.QUALITY_MAX_H[q]), "render cap follows quality %d" % q)
	main.pv.set_quality(main.quality)
	for point in [Vector2(62,84),Vector2(55,66),Vector2(34,58),Vector2(40,12),Vector2(62,21)]:
		fc.teleport(point)
		var offset := Vector2(fc.pos.x,fc.pos.z)-MapGrid.to_world(point,fc.half())
		check(offset.is_equal_approx(Vector2(0,2200)) and fc.yaw == 0 and fc.pitch < 0, "uniform free camera approach at %s" % point)
	for grid in [Vector2(12,86),Vector2(88,15),Vector2(65,52)]:
		fc.teleport(grid)
		await _frames(3)
		check(main._summer and main.mountains.forest.painted and main.pv.style_h == 720, "summer across Valdmark at %s" % grid)
	fc.teleport(Vector2(62,84))
	check(main._summer and fc.yaw == 0.0, "free camera frames the alpine runway and summit")
	# the joystick pushed up flies north, level
	fc.yaw = 0.0
	var p0 := fc.pos
	var sc := fc.stick_center()
	_touch(sc, true, 3)
	_drag(sc + Vector2(0, -fc.stick_radius()), 3)
	await get_tree().create_timer(0.6).timeout
	_touch(sc, false, 3)
	await _frames(2)
	check(fc.pos.z < p0.z - 20.0 and absf(fc.pos.y - p0.y) < 1.0 and fc.stick == Vector2.ZERO, "joystick up: flies north, level (%.0f m)" % (p0.z - fc.pos.z))
	check(main.cam.global_position.distance_to(fc.pos) < 1.0, "the game camera follows the free camera")
	# no collisions: under the ground stays under the ground
	fc.pos.y = fc.ground_y() - 150.0
	var under := fc.pos.y
	await _frames(5)
	check(absf(fc.pos.y - under) < 1.0, "no collisions: the camera stays inside the mountain")
	# a swipe looks round
	var y0 := fc.yaw
	var mid: Vector2 = main.get_viewport().get_visible_rect().size * Vector2(0.55, 0.5)
	_touch(mid, true, 4)
	_drag(mid + Vector2(-120, 0), 4)
	_touch(mid + Vector2(-120, 0), false, 4)
	await _frames(2)
	check(fc.yaw > y0 + 0.2, "a swipe to the left turns the view left")
	# teleport to a key point
	fc.teleport(pts[1]["grid"])
	await _frames(2)
	var gg := fc.grid()
	check(Vector2(-sin(fc.yaw), -cos(fc.yaw)).dot(gg.direction_to(Vector2(55, 66))) > 0.98 and gg.y > 66.0 and fc.pos.y > fc.ground_y() + 100.0 and fc.pitch < 0.0, "POINTS: teleport in front of the capital, looking at it (%.1f, %.1f)" % [gg.x, gg.y])
	var city: MountainWorld.Capital = main.mountains.capital
	check(city.is_visible_in_tree() and Vector2(city.position.x,city.position.z) == MapGrid.to_world(pts[1]["grid"],fc.half()), "capital is at the mapped city centre")
	check(city.houses >= 260 and city.chimneys.size() == 4, "capital has %d houses and four mill stacks" % city.houses)
	check(city.triangles < 55000 and city.get_child_count() == 6, "capital uses six batches (%d static triangles)" % city.triangles)
	var clear_route := true
	for p in city.streets[0]:
		clear_route = clear_route and not Rect2(-515,-410,1030,832).has_point(p) and not Rect2(316,-831,570,387).has_point(p)
	check(clear_route, "bus loop clears the old walls and mills")
	# The headless renderer does not retain MultiMesh transforms.
	var bus := city._bus_pose(0,0).origin
	var walker := city._walker_pose(0,0).origin
	check(city.buses.instance_count == 5 and bus.distance_to(city._bus_pose(0,2).origin)>28, "city bus follows the curved road")
	check(city.walkers.instance_count == 24 and walker.distance_to(city._walker_pose(0,2).origin)>5, "market visitors move")
	var clear_lots := true
	for lot in city.lots:
		var centre := Vector2(lot.x,lot.z)
		for path in city.streets:
			for i in range(1,path.size()):
				if centre.distance_to(Geometry2D.get_closest_point_to_segment(centre,path[i-1],path[i])) < lot.y+13:
					clear_lots = false
	check(clear_lots, "suburban roof footprints clear the curved lanes")
	check(main.mountains.forest.density(city.position.x,city.position.z) == 0.0, "forest streaming keeps the square clear")
	fc.teleport(Vector2(34, 58))
	var port_world: MountainWorld = main.mountains
	check(port_world.harbour != null and port_world.harbour.is_visible_in_tree() and port_world.harbour.get_child_count() >= 10, "Cold Harbour loads its quay, ships and warehouses")
	check(fc.yaw == 0 and fc.pitch < 0 and fc.pos.y > fc.ground_y(), "Cold Harbour approach looks across the liman")
	check(is_equal_approx(port_world.height(-10040, 4695), 76.0) and not port_world.is_water(-10040, 4695), "lighthouse pier is above water")
	check(port_world.is_water(-9940, 5120), "shipping channel stays open")
	await _frames(3)
	check(main.daynight.pixel_sky and not main.pixel_art and main.pv.style_h == 720, "daylight harbour uses the summer sky and HD target")
	main.daynight.t = 0.02
	await _frames(3)
	check(main._summer and main.daynight.pixel_sky and not main.pixel_art and main.pv.style_h == 720, "harbour keeps summer and HD at night")
	fc._apply_time()
	fc.teleport(Vector2(40, 12))
	await _frames(3)
	check(main._summer and main.daynight.pixel_sky and not main.pixel_art and main.pv.style_h == 720, "summer continues across the northern coast")
	check(fc.pos.y >= fc.ground_y()+149.9 and fc.yaw == 0.0, "POINTS: coastal approach to the Citadel")
	fc.teleport(Vector2(62, 21))
	check(fc.pos.y >= fc.ground_y()+149.9 and fc.pitch < 0.0, "POINTS: approach to the winding pass")
	var harbour: MountainWorld.Harbour = port_world.harbour
	_test_village_rail(port_world, harbour.railway)
	var street := harbour.street
	var graded := true
	var clear_street := true
	for sample in 256:
		var point := street.sample_baked(street.get_baked_length() * sample / 256.0) + harbour.position
		var clearance := point.y - port_world.height(point.x, point.z)
		clear_street = clear_street and port_world.forest.density(point.x, point.z) == 0.0
		graded = graded and clearance > 0.2 and clearance < 1.5
	check(clear_street, "fir placement excludes the village street")
	check(graded, "village street follows the graded terrace")
	check(street.sample_baked(0).distance_to(street.sample_baked(street.get_baked_length())) < 0.1, "village street closes without a jump")
	check(harbour.chimneys.size() == 8 and harbour.shuttles.size() == 2, "village chimneys and civilian traffic load")
	var bus_start := harbour.shuttles[0].position
	harbour.street_distance += 8.0
	harbour._move_shuttles()
	check(harbour.shuttles[0].position.distance_to(bus_start) > 7.8, "bus moves along the village street")
	for stream: Vector2 in harbour.STREAMS:
		var downstream := true
		var last_height := INF
		for knot: Vector4 in harbour.CASCADE:
			var x := harbour.position.x + knot.x
			var z := harbour.position.z + stream.x + knot.z
			downstream = downstream and knot.y < last_height and port_world.height_raw(x,z) < harbour.position.y + knot.y
			last_height = knot.y
		check(downstream, "water flows downhill above the cliff at %d" % stream.x)
		var mouth: Vector4 = harbour.CASCADE.back()
		check(mouth.y < 0 and port_world.is_water(harbour.position.x+mouth.x,harbour.position.z+stream.x+mouth.z), "cascade enters the liman")
	var original_quality := harbour.ambient_quality
	harbour._set_ambient_quality(0)
	check(not harbour.water_mist.visible, "low quality omits cascade spray")
	check(not harbour.flock.visible and not harbour.snowfall.visible, "low quality skips harbour birds and snow")
	harbour._set_ambient_quality(1)
	check(harbour.flock.visible and harbour.snowfall.visible and harbour.snowfall.multimesh.visible_instance_count == 256, "medium quality limits harbour snowfall")
	harbour._set_ambient_quality(2)
	check(harbour.water_mist.visible and harbour.water_mist.multimesh.instance_count == 48, "spray at four cascade impacts")
	check(harbour.snowfall.multimesh.visible_instance_count == 768 and harbour.flock.multimesh.instance_count == 12, "high quality enables full harbour batches")
	harbour._set_ambient_quality(original_quality)
	var occupied := false
	for berth: Vector4 in harbour.BERTHS:
		var pose := Transform3D(Basis(Vector3.UP, berth.w), harbour.position + Vector3(berth.x, 0, berth.y))
		for z in [-100, -60, 0, 60, 108]:
			for side in [-16, 16]:
				var hull_point := pose * (Vector3(side, 0, z) * berth.z)
				occupied = occupied or not port_world.is_water(hull_point.x, hull_point.z)
	check(not occupied, "both freighters have water under the bow, beam and stern")
	var route_clear := true
	for sample in 128:
		var pose := harbour.route.sample_baked_with_rotation(harbour.route.get_baked_length() * sample / 128.0)
		for bow in [-32,32]:
			for side in [-11,11]:
				var corner := harbour.position + pose * Vector3(side,0,bow)
				route_clear = route_clear and port_world.is_water(corner.x, corner.z)
				for berth: Vector4 in harbour.BERTHS:
					var offset := corner - harbour.position - Vector3(berth.x, 0, berth.y)
					var local := offset.rotated(Vector3.UP, -berth.w) / berth.z
					route_clear = route_clear and (absf(local.x) > 18 or absf(local.z) > 108)
	check(route_clear, "Cold Harbour barge hulls stay in open water around the full loop")
	check(port_world.height(-10000, 5580) > 90.0, "Cold Harbour foreground headland rises above the ice")
	# Sample the seaward face and the village side of the same terrace.
	var steepest := 0.0
	for z in range(3750,4300,40):
		for x in range(-9750,-9510,10):
			steepest = maxf(steepest,port_world.height(x+48,z)-port_world.height(x,z))
	check(steepest > 55.0, "harbour cliff rises over 55 m in 48 m (%.1f m)" % steepest)
	check(port_world.is_water(-9850,4070), "open channel below the harbour cliff")
	check(port_world.height(-9250, 4200) > 130.0, "Cold Harbour village stands above the docks")
	fc.teleport(Vector2(34, 58))
	var initial := harbour.boats[0].position
	await _frames(5)
	check(harbour.boats[0].position.distance_to(initial) > 0.01 and harbour.wash.get_surface_count() == 3, "barge convoy moves with three wakes in free camera")
	# time of day
	var t0: float = main.daynight.t
	fc._button("time")
	check(not is_equal_approx(main.daynight.t, t0), "TIME switches the time of day")
	fc._button("hide")
	check(fc.ui_hidden, "HIDE hides the interface")
	main._go_back()
	check(not fc.ui_hidden and main.state == main.State.FREECAM, "back: the interface comes back first")
	main._go_back()
	await _frames(4)
	check(_on_title(main) and main.hud.visible and not fc.active, "back again: the main menu")


## The Valdmark map (MAP_SPEC.md): what the missions need is where MAP_SPEC
## puts it, and the rings of detail join without cracks.
func _check_valdmark(mw: MountainWorld) -> void:
	var W := func(x: float, y: float) -> Vector2: return MapGrid.to_world(Vector2(x, y), 32000.0)
	var H := func(x: float, y: float) -> float:
		var w: Vector2 = W.call(x, y)
		return mw.height_raw(w.x, w.y)
	var water := func(x: float, y: float) -> bool:
		var w: Vector2 = W.call(x, y)
		return mw.is_water(w.x, w.y)
	check(mw.size == 80000.0 and mw.hn == 2560 and mw.hmap.size() == 2560 * 2560 and mw.rings.size() == MountainWorld.RING_LEVELS and not mw.terrain.visible, "Valdmark: 80 km of ground at 31 m, drawn as %d rings of detail" % mw.rings.size())
	var tris := 0
	for r in mw.rings:
		tris += (r.mesh as ArrayMesh).surface_get_array_index_len(0) / 3
	check(tris < 200000, "the rings: %d triangles, 7 levels down to the 7.8 m detail (the old map's single plane had 524 288)" % tris)
	var fir := mw.forest.fir_distant
	check(fir.surface_get_array_len(0) == 24 and fir.get_aabb().size.y >= FirForest.TREE_H, "distant firs keep their full silhouette in eight triangles")
	# the sea (x 0..30) and the sea missions' points
	var sea := true
	for p in [[8, 28], [14, 60], [24, 53], [10, 5], [20, 90]]:
		sea = sea and water.call(p[0], p[1])
	check(sea, "MAP_SPEC 2: the sea on the west, the prologue, the sea battle and the barges on open water")
	# the river Siver: water at the bridges, the pontoon, the ice fields
	var river := true
	var bad: Array = []
	for p in [[50, 51], [65, 52], [80, 50], [58, 49], [72, 51.5], [43, 49.5]]:
		if not water.call(p[0], p[1]):
			river = false
			bad.append(p)
	# (in the gorge it is narrow: look for it across the gorge)
	for x in [92.0, 95.0, 98.0]:
		var found := false
		for k in 61:
			found = found or water.call(x, 49.5 + k * 0.05)
		if not found:
			river = false
			bad.append([x, "gorge"])
	check(river, "the river runs through the three bridges, the pontoon, both ice fields and the gorge %s" % [bad])
	# the river's valley floor is low beside the water (farther out the
	# hills begin), the gorge deep
	check(H.call(65, 53.5) < 160.0 and H.call(43, 48) < 160.0, "the floodplain beside the river is low (%.0f, %.0f m)" % [H.call(65, 53.5), H.call(43, 48)])
	var gw: float = maxf(H.call(95, 49), H.call(95, 54))
	check(gw > H.call(95, 51.5) + 300.0, "where it crosses the eastern ridge the river runs in a deep gorge (walls %.0f m)" % gw)
	# Cold Harbour on the liman, land between the liman and the sea
	check(water.call(34, 57.4) and not water.call(35.8, 58.0) and water.call(32.6, 53.5) and not water.call(30.1, 55.0), "Cold Harbour: the port on the liman's shore, a spit between the liman and the sea")
	# the fjord to the Citadel's rock
	check(water.call(36, 11.7) and water.call(31, 12.4) and absf(H.call(40, 12) - 420.0) < 15.0, "the fjord runs from the sea to the Citadel's rock (%.0f m)" % H.call(40, 12))
	# the mountains
	var south: float = (H.call(50, 90) + H.call(75, 92) + H.call(40, 85)) / 3.0
	var north: float = (H.call(50, 8) + H.call(75, 10) + H.call(85, 5)) / 3.0
	check(south > 700.0 and north > 700.0, "Valdmark's mountains in the south (%.0f m), Korven's in the north (%.0f m)" % [south, north])
	# A high average alone also passes for a featureless plateau. Check
	# the two landmark summits against their approaches from the valley.
	var korven: float = H.call(66, 8)
	var valdmark: float = H.call(47, 89)
	check(korven > 2700.0 and korven - H.call(66, 14) > 1600.0, "Korven summit rises above the northern approach (%.0f m)" % korven)
	check(valdmark > 2500.0 and valdmark - H.call(47, 83) > 1400.0, "Valdmark summit rises above the southern foothills (%.0f m)" % valdmark)
	# The high massifs must retain their smooth stamp profile. The carved
	# joints are confined to the two cliff sites below.
	var relief := 0.0
	var center: Vector2 = W.call(72, 86)
	for i in range(-7, 7):
		for j in range(-7, 7):
			var point := center + Vector2(i, j) * MountainWorld.DETAIL_T * 4.0
			relief += absf(mw.detail_res(point.x, point.y))
	check(relief / 196.0 < 3.0, "upper Valdmark retains the original stamp relief")
	var keep: Vector2 = W.call(40, 12)
	check(mw.is_water(keep.x-520, keep.y) and mw.height(keep.x-420, keep.y) > 160.0 and mw.height(keep.x-250, keep.y) > 400.0, "the fjord rises in two cliff steps to the runway")
	var pass_at: Vector2 = W.call(62, 21)
	var clear_deck := true
	var deep_spans := 0
	for z in range(-1920, 1921, 12):
		var deck := preload("res://scripts/north_landmarks.gd").road(z)
		var gap := deck.y - mw.height(pass_at.x + deck.x, pass_at.y + deck.z)
		clear_deck = clear_deck and gap > -0.5
		if gap > 150.0:
			deep_spans += 1
	check(clear_deck and deep_spans > 50, "the winding viaduct clears the pass and crosses the ravine")
	check(mw.landmarks != null and mw.landmarks.visible and mw.landmarks.convoy.instance_count == 18, "the pass and the Citadel are present on Valdmark")
	var scenery := mw.painted_sites
	var anchored := scenery!=null and scenery.visible
	for poi in MapGrid.points():
		if poi.id not in scenery.BATCHES:
			continue
		var mesh: MeshInstance3D = scenery.batches[poi.id]
		var at := MapGrid.to_world(poi.grid,32000.)
		anchored = anchored and Vector2(mesh.position.x,mesh.position.z).is_equal_approx(at)
		anchored = anchored and mesh.mesh.surface_get_array_len(0)>150 and mesh.visibility_range_end > 0.
	check(anchored, "painted landmarks anchored to canonical map points")
	check(scenery.batches.size()==14 and scenery.triangles < 40000, "regional scenery stays within its mesh budget")
	var strips := scenery.runways.size()==3
	for key in ["krota","vels","transport_field"]:
		var site: Vector3 = scenery.origins[key]
		var span: float = scenery.runways[key]
		var h := mw.height(site.x,site.z)
		for i in range(-12,13):
			var x := site.x+span*i/12.
			strips = strips and absf(mw.height(x,site.z)-h)<8. and mw.forest.density(x,site.z)==0.
	check(strips, "three satellite strips follow clear, level meadows")
	check(mw.forest.density(21760.,-5120.)==0. and not mw.is_water(21760.,-5120.), "the Wolf Ravine road stays dry and clear")
	check(scenery.batches.has("siver_falls") and mw.is_water(28800.,830.) and mw.is_water(30310.,833.), "eastern stone arch and truss span the Siver")
	check(scenery.batches["harbour"].get_aabb().end.z < -395., "fishing pier stays north of the moving lighter route")
	# flat sites stage 2 builds on
	var flat := true
	for p in [[62, 84], [55, 66], [52, 36], [72, 36], [86, 76]]:
		var lo := INF
		var hi := -INF
		for o in [Vector2(-0.6, 0), Vector2(0.6, 0), Vector2(0, -0.6), Vector2(0, 0.6), Vector2.ZERO]:
			var hh: float = H.call(p[0] + o.x, p[1] + o.y)
			lo = minf(lo, hh)
			hi = maxf(hi, hh)
		flat = flat and hi - lo < 30.0
	check(flat, "the airfields, the capital and Vels stand on flat ground (+-400 m within 30 m)")
	# the pass, the Stone Tooth and its gorges
	check(H.call(62, 21) < 1150.0 and maxf(H.call(56, 21), H.call(68, 21)) > H.call(62, 21) + 200.0, "the pass is a saddle through Korven's range (%.0f m)" % H.call(62, 21))
	var tooth: float = H.call(91, 29)
	check(tooth > 2500.0 and tooth > H.call(85, 29) + 1000.0, "the Stone Tooth stands high (%.0f m)" % tooth)
	var gorge_ok := true
	for y in [36.0, 40.0, 44.0]:
		var fl: float = minf(H.call(89.9, y), H.call(90.2, y))
		gorge_ok = gorge_ok and fl < 900.0
	check(gorge_ok and H.call(91.5, 40) > H.call(90.2, 40) + 300.0, "gorges lead to the Tooth from the south, the floor 300+ m under the walls")
	# Wolf Ravine: a dry gully in the eastern ridge's foothills, its floor
	# under both banks
	var wolf := true
	for p in [[84.2, 41.8], [83.6, 43.0]]:
		var fl: float = H.call(p[0], p[1])
		wolf = wolf and fl > 60.0 and fl < H.call(p[0] + 0.45, p[1] + 0.22) - 20.0 and fl < H.call(p[0] - 0.45, p[1] - 0.22) - 20.0
	check(wolf, "Wolf Ravine is a dry gully, its floor under both banks")
	# no cracks: on every ring's outer edge each odd vertex is flagged to
	# take its two neighbours' average (the shader), so it lies on the
	# coarser ring's edge
	var flagged := true
	for r in mw.rings:
		var arr := (r.mesh as ArrayMesh).surface_get_arrays(0)
		var cols: PackedColorArray = arr[Mesh.ARRAY_COLOR]
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
		var half := MountainWorld.RING_N * 0.5 * uvs[0].x
		var nx := 0
		var nz := 0
		for i in cols.size():
			nx += int(cols[i].r > 0.5)
			nz += int(cols[i].g > 0.5)
			if cols[i].r > 0.5 and absf(absf(verts[i].z) - half) > 0.01:
				flagged = false
		flagged = flagged and nx == MountainWorld.RING_N and nz == MountainWorld.RING_N
	check(flagged, "the rings meet without cracks: the odd vertices on every outer edge are flagged for averaging")

func test_free_flight(main: Node) -> void:
	print("[free flight]")
	var keep := FlightTuning.values()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(FlightTuning.USER_PATH))
	check(_on_title(main), "free flight: starts from the main menu")
	check(await _tap_menu(main, "FREE_FLIGHT"), "the main menu has FREE FLIGHT")
	await _frames(6)
	var j: Jet = main.jet
	check(main._free_flight and main.state == main.State.PLAY and not main._in_mission and not main.match_rules.running and main.fleet.planes.size() == 1 and main.world_map.current()["id"] == Maps.MAIN, "free flight: flying over the mountains, no mission, no enemies")
	var pp: PhysicsPanel = main.physics_ui
	pp.write_res = false # never rewrite the shipped config from a test
	await _tap_at(pp.button_rect().get_center())
	check(pp.open, "«ФІЗИКА» opens the panel")
	var no_hint: Array = []
	for g in PhysicsPanel.GROUPS:
		for r in g[1]:
			for v in (r if r is Array else [r]):
				if str(PhysicsPanel.HINTS.get(v, "")).length() < 20 or not PhysicsPanel.NAMES.has(v):
					no_hint.append(v)
	check(no_hint.is_empty(), "every Physics panel slider has a name and a hint line %s" % [no_hint])
	# a slider: roll rate to its top, at once; the panel touch is not the guns' or the view's
	pp._layout()
	var ri := -1
	for i in pp._rows.size():
		if pp._rows[i][1] == "row" and PhysicsPanel.row_var(pp._rows[i][2]) == "roll_rate_deg":
			ri = i
	var tr: Rect2 = pp._track(pp._rows[ri][0])
	_touch(tr.end + Vector2(20, 0), true)
	await _frames(2)
	check(FlightTuning.roll_rate_deg == 400.0 and not main.controls.fire and not main.controls.looking, "a slider acts at once (roll rate %.0f), the touch is the panel's" % FlightTuning.roll_rate_deg)
	_drag(tr.position + tr.size * Vector2(0.5, 0.5), 0)
	await _frames(2)
	_touch(tr.position + tr.size * Vector2(0.5, 0.5), false)
	await _frames(2)
	check(absf(FlightTuning.roll_rate_deg - 215.0) < 6.0, "dragging the slider sets it (%.0f)" % FlightTuning.roll_rate_deg)
	# the steering mode switch
	pp._layout()
	var mode_r: Rect2 = pp._rows[0][0]
	await _tap_at(pp._mode_rect(mode_r, 0).get_center())
	check(FlightTuning.steer_mode == 0, "mode switch: classic")
	await _tap_at(pp._mode_rect(mode_r, 1).get_center())
	check(FlightTuning.steer_mode == 1, "mode switch: like WT")
	# the joystick still flies while the panel is open
	var jp: Vector2 = main.controls.button_center("stick")
	_touch(jp, true, 1)
	await _frames(1)
	_drag(jp + Vector2(main.controls.drag_radius, 0), 1)
	await _frames(2)
	check(main.controls.stick.x > 0.9, "the joystick works with the panel open (%.2f)" % main.controls.stick.x)
	_touch(jp, false, 1)
	await _frames(2)
	# targets on / off
	pp._layout()
	await _tap_at(pp._btn["targets"].get_center())
	check(main.fleet.planes.size() == 4, "«Мішені»: three target planes (%d planes)" % main.fleet.planes.size())
	await _frames(30)
	var tb: Jet = main.fleet.planes[1] if main.fleet.planes[0] == j else main.fleet.planes[0]
	check(tb.alive and tb.brain is TargetBrain and tb.shots_fired == 0, "targets fly and never shoot")
	await _tap_at(pp._btn["targets"].get_center())
	check(main.fleet.planes.size() == 1, "targets off")
	# pause: everything stops, the panel still works
	await _tap_at(pp._btn["pause"].get_center())
	var p0 := j.position
	await _frames(10)
	check(j.position == p0 and pp.paused, "«Пауза»: the plane stops")
	await _tap_at(pp._btn["pause"].get_center())
	await _frames(5)
	check(j.position != p0, "pause off: flying again")
	# the data box shows what the plane does
	check(pp.flying and pp.visible, "the live data box is on")
	# save a preset (user:// + the clipboard)
	await _tap_at(pp._btn["save"].get_center())
	check(FileAccess.file_exists(FlightTuning.PRESET_PATH), "«Зберегти як мій пресет» writes the preset")
	var txt := FileAccess.get_file_as_string(FlightTuning.PRESET_PATH)
	check(txt.contains("roll_rate_deg = 215") and txt.contains("[camera]"), "the preset holds the numbers (cfg format)")
	# leave without applying: the numbers go back
	main._on_pause()
	await _frames(2)
	check(main.menu.visible and main.state == main.State.PAUSE, "pause in free flight: its own menu")
	await _tap_menu(main, "FF_EXIT")
	await _frames(10)
	check(_on_title(main) and not main._free_flight, "«Вийти в меню»: back on the main menu")
	check(FlightTuning.roll_rate_deg == float(keep["roll_rate_deg"]), "not applied: the numbers went back (%.0f)" % FlightTuning.roll_rate_deg)
	# the preset loads back; «Застосувати для всієї гри» keeps them after the flight
	main.start_free_flight()
	await _frames(4)
	await _tap_at(pp.button_rect().get_center())
	pp._layout()
	await _tap_at(pp._btn["load"].get_center())
	check(FlightTuning.roll_rate_deg == 215.0, "«Мій пресет» loads the saved numbers")
	await _tap_at(pp._btn["apply"].get_center())
	check(FileAccess.file_exists(FlightTuning.USER_PATH), "«Застосувати для всієї гри» saves them")
	main._to_title()
	await _frames(4)
	check(FlightTuning.roll_rate_deg == 215.0, "applied: they stay after the flight")
	# «Скинути до стандартних»
	main.start_free_flight()
	await _frames(4)
	await _tap_at(pp.button_rect().get_center())
	pp._layout()
	await _tap_at(pp._btn["reset"].get_center())
	check(FlightTuning.roll_rate_deg == float(FlightTuning.defaults["roll_rate_deg"]), "«Скинути до стандартних» (%.0f)" % FlightTuning.roll_rate_deg)
	main._to_title()
	await _frames(4)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(FlightTuning.USER_PATH))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(FlightTuning.PRESET_PATH))
	FlightTuning.set_values(keep)
	main._on_tuning_changed("")
	check(_on_title(main), "free flight test: back on the main menu")


## Simulated touches on every piece of touch UI.
func test_touch(main: Node) -> void:
	print("[touch]")
	get_tree().root.size = Vector2i(1344, 648)
	await _frames(2)
	print("    viewport %s" % main.get_viewport().get_visible_rect().size)
	check(main.state == main.State.TITLE and main.menu.visible and main.menu.title == "TITLE_NAME", "title menu: ВАЛЬДМАРК")
	var labels: Array = []
	for it in main.menu.items:
		labels.append(str(it[0]))
	check(labels.size() == 4 and (labels[0] == "C_CAMPAIGN" or labels[0] == "C_CONTINUE") and labels[1] == "HANGAR" and labels[2] == "FREE_FLIGHT" and labels[3] == "SETTINGS", "main menu: campaign, hangar, free flight, settings %s" % [labels])
	check(main.airfield != null and main.airfield.built and main.airfield.plane != null, "the menu shows the airfield with the number 7 fighter")
	await test_menu_flow(main)
	await test_free_flight(main)
	await test_free_cam(main)
	var start: Vector2 = main.menu.button_center(0)
	_touch(start, true)
	await _frames(3)
	_touch(start, false)
	await _frames(3)
	check(main.campaign_ui.visible and main.campaign_ui.page == "campaign", "tap on CAMPAIGN opens the campaign screen")
	# --- mission start: level, nose on the first objective, no blink,
	# flying during the countdown with the stick asleep
	main.start_campaign("m01")
	await _frames(2)
	var j: Jet = main.jet
	var m1 := Campaign.mission("m01")
	var goal: Vector3 = main.campaign.first_target(m1, 0)
	var to_goal := Vector3(goal.x - j.position.x, 0.0, goal.z - j.position.z).normalized()
	var fw := Vector3(j.forward3().x, 0.0, j.forward3().z).normalized()
	check(main.match_rules.countdown > 2.0 and not main.controls.enabled, "countdown: the stick waits")
	check(absf(j.roll) < 0.02 and absf(j.pitch) < 0.05 and fw.dot(to_goal) > 0.98, "spawn: wings level, nose on the first objective (bank %.2f, dot %.2f)" % [j.roll, fw.dot(to_goal)])
	check(j.speed >= j.base_speed() * 0.95 and j.invuln <= 0.0, "spawn: cruise speed, no blinking")
	var cam_d: float = main.cam.global_position.distance_to(j.position)
	var behind: float = (j.position - main.cam.global_position).normalized().dot(j.forward3())
	check(cam_d < main.cam.chase_distance(j) * 1.3 and behind > 0.9, "the camera starts right behind the plane (%.0f units, %.2f)" % [cam_d, behind])
	var p0 := j.position
	await _frames(10)
	check(j.position.distance_to(p0) > 5.0, "the plane already flies during the countdown")
	main.match_rules.countdown = 0.01
	await _frames(3)
	check(main.controls.enabled, "after the countdown the stick wakes up")
	main.campaign.stop()
	main.fleet.clear_bots()
	var c: Controls = main.controls
	# --- the fixed joystick, bottom left
	var vs := c.get_viewport().get_visible_rect().size
	var jp: Vector2 = c.button_center("stick")
	check(jp.x < vs.x * 0.3 and jp.y > vs.y * 0.55, "the joystick sits bottom left (%s)" % jp)
	_touch(jp, true, 1)
	await _frames(1)
	_drag(jp + Vector2(c.drag_radius * 0.65, -c.drag_radius * 0.65), 1)
	await _frames(2)
	check(c.stick.x > 0.2 and c.stick.y > 0.2, "joystick up-right: bank right, nose up (stick=%s)" % c.stick)
	check(c.drag_start == jp, "the joystick stays where it is")
	_drag(jp + Vector2(0, c.drag_radius), 1)
	await _frames(2)
	check(c.stick.y < -0.5, "joystick down: nose down (%.2f)" % c.stick.y)
	c.invert = true
	await _frames(2)
	check(c.stick.y > 0.5, "inverted: joystick down raises the nose (%.2f)" % c.stick.y)
	c.invert = false
	# a quarter of the screen height across
	check(absf(c.drag_radius * 2.0 - vs.y * 0.25) < 2.0, "the joystick is a quarter of the screen height across (%.0f of %.0f px)" % [c.drag_radius * 2.0, vs.y])
	# a static ring: past the ring = still full that way, the ring stays put;
	# full deflection is a short move, inside the ring
	_drag(jp + Vector2(c.drag_radius * 2.0, 0), 1)
	await _frames(2)
	check(c.drag_start == jp and c.stick.x > 0.95, "past the ring: full right, the ring stays where it is (%.2f)" % c.stick.x)
	_drag(jp + Vector2(c.drag_radius * FlightTuning.stick_full, 0), 1)
	await _frames(2)
	check(c.stick.x > 0.97, "full deflection inside the ring, at %.0f%% of its radius (%.2f)" % [FlightTuning.stick_full * 100.0, c.stick.x])
	_drag(jp + Vector2(-c.drag_radius * 0.9, 0), 1)
	await _frames(2)
	check(c.stick.x < -0.95 and c.drag_start == jp, "back the other way: full left at once (%.2f)" % c.stick.x)
	_touch(c.drag_pos, false, 1)
	await _frames(2)
	check(c.drag_start == jp and c.stick == Vector2.ZERO, "let go: centred")
	# joystick on the right: FIRE / MISSILE / LOOP move to the left, look to the left half
	main.settings_ui.set_value("stick_side", 1)
	await _frames(2)
	var jr: Vector2 = c.button_center("stick")
	var fr: Vector2 = c.button_center("fire")
	check(jr.x > vs.x * 0.6 and fr.x < vs.x * 0.4 and c.button_center("missile").x < vs.x * 0.5 and c.button_center("loop").x < vs.x * 0.5, "joystick right: stick %s on the right, fire %s on the left" % [jr, fr])
	check(not Rect2(jr - Vector2.ONE * c.drag_radius, Vector2.ONE * c.drag_radius * 2.0).intersects(c.throttle_rect), "joystick right: clear of the throttle lever")
	_touch(jr, true, 1)
	await _frames(1)
	_drag(jr + Vector2(-c.drag_radius, 0), 1)
	await _frames(2)
	check(c.stick.x < -0.9, "joystick right: works (%.2f)" % c.stick.x)
	_touch(c.drag_pos, false, 1)
	main.settings_ui.set_value("stick_side", 0)
	await _frames(2)
	check(c.button_center("stick") == jp, "joystick back on the left")
	# FIRE + throttle into the afterburner zone with two more fingers
	_touch(c.button_center("fire"), true, 2)
	_touch(c.throttle_point(0.5), true, 3)
	await _frames(1)
	_drag(c.throttle_point(1.0), 3)
	await _frames(2)
	check(c.fire, "FIRE button held")
	check(c.boost and c.throttle > 0.95, "throttle pushed into the AB zone (%.2f)" % c.throttle)
	_drag(c.throttle_point(0.4), 3)
	await _frames(1)
	_touch(c.button_center("fire"), false, 2)
	_touch(c.throttle_point(0.4), false, 3)
	_touch(jp, false, 1)
	await _frames(2)
	check(not c.fire and not c.boost and c.stick == Vector2.ZERO, "buttons released, stick back to neutral")
	check(absf(c.throttle - 0.4) < 0.05, "throttle stays where it was left (%.2f)" % c.throttle)
	# dead zone: a tiny wiggle does nothing; half deflection is gentler than linear
	_touch(jp, true, 1)
	await _frames(1)
	_drag(jp + Vector2(c.drag_radius * FlightTuning.stick_full * FlightTuning.dead_zone * 0.6, 0), 1)
	await _frames(2)
	check(c.stick == Vector2.ZERO, "dead zone ignores tiny movements")
	_drag(jp + Vector2(c.drag_radius * FlightTuning.stick_full * 0.5, 0), 1)
	await _frames(2)
	check(c.stick.x > 0.1 and c.stick.x < 0.4, "response curve: half deflection -> gentle (%.2f)" % c.stick.x)
	_touch(c.button_center("fire"), true, 2)
	await _frames(2)
	check(c.fire and c.stick.x > 0.1, "multitouch: steer + hold FIRE")
	_touch(c.button_center("fire"), false, 2)
	# double tap with a second finger WHILE steering = flares
	j.flares = 5
	j.flares_active = 0.0
	var free := Vector2(vs.x * 0.7, vs.y * 0.3)
	for k in 2:
		_touch(free, true, 4)
		await _frames(1)
		_touch(free, false, 4)
		await _frames(1)
	check(j.flares == 4 and c.dragging, "double tap releases flares while the stick is held (%d)" % j.flares)
	_touch(jp, false, 1)
	await _frames(10)
	j.flares_active = 0.0
	# a single tap does nothing
	_touch(free, true, 1)
	await _frames(1)
	_touch(free, false, 1)
	await _frames(25)
	check(j.flares == 4 and j.man == Jet.M_NONE, "single tap does nothing")
	# LOOP
	j.man = Jet.M_NONE
	_touch(c.button_center("loop"), true)
	await _frames(2)
	_touch(c.button_center("loop"), false)
	await _frames(2)
	check(j.man == Jet.M_LOOP, "LOOP button starts a loop")
	j.man = Jet.M_NONE
	j.set_attitude(j.yaw)
	# VIEW
	var mode_before: int = main.cam.mode
	_touch(c.button_center("view"), true)
	await _frames(2)
	_touch(c.button_center("view"), false)
	await _frames(2)
	check(main.cam.mode != mode_before, "VIEW button cycles the view")
	var seen := {}
	for k in 4:
		main.cam.cycle_mode()
		seen[main.cam.mode] = true
	check(seen.size() == 2 and seen.has(GameCamera.Mode.CHASE) and seen.has(GameCamera.Mode.COCKPIT), "VIEW toggles only chase <-> cockpit")
	main.cam.mode = mode_before
	# drag in the free area on the right = look around, springs back
	for md in [GameCamera.Mode.COCKPIT, GameCamera.Mode.CHASE]:
		main.cam.mode = md
		_touch(free, true, 5)
		await _frames(1)
		_drag(free + Vector2(-300, 0), 5)
		await _frames(25)
		var looked: float = main.cam.look.x
		_touch(free + Vector2(-300, 0), false, 5)
		# the view swings back gently (headless frames run faster than real time)
		for k in 600:
			await get_tree().process_frame
			if absf(main.cam.look.x) < 0.1:
				break
		check(main.cam.mode == md and looked > 0.3 and absf(main.cam.look.x) < 0.1,
			"right-side drag looks left (%.2f rad) in view %d, then springs back (%.2f)" % [looked, md, main.cam.look.x])
	main.cam.mode = mode_before
	# PAUSE -> RESUME
	_touch(c.button_center("pause"), true)
	await _frames(2)
	_touch(c.button_center("pause"), false)
	await _frames(2)
	check(main.state == main.State.PAUSE and get_tree().paused, "pause button pauses")
	var resume: Vector2 = main.menu.button_center(0)
	_touch(resume, true)
	await _frames(3)
	_touch(resume, false)
	await _frames(2)
	check(main.state == main.State.PLAY and not get_tree().paused, "RESUME button resumes")


func test_launch() -> void:
	print("[launch]")
	var scene: PackedScene = load("res://main.tscn")
	check(scene != null, "main scene loads")
	if scene == null:
		return
	var main := scene.instantiate()
	check(main.has_method("start_campaign"), "main script compiled")
	if not main.has_method("start_campaign"):
		return
	get_tree().root.add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	check(main.mountains != null and main.mountains.visible and main.world_map.current()["id"] == Maps.MAIN, "the main map (Valdmark) is loaded at start")
	await test_touch(main)
	main.jet.autopilot = true
	var start: Vector3 = main.jet.position
	await get_tree().create_timer(3.0).timeout
	check(main.jet.position.distance_to(start) > 50.0, "jet flies (%.0f units)" % main.jet.position.distance_to(start))
	check(main.state == main.State.PLAY, "game running")
	# contrails: high up, the trail keeps its points and builds a ribbon
	var ct := Contrails.new()
	ct.cam = main.cam
	main.add_child(ct)
	var j: Jet = main.jet
	var keep: Vector3 = j.position
	for i in 12:
		j.position = main.cam.global_position + Vector3(0, 0, -300.0 - i * 20.0)
		j.position.y = 3000.0
		ct.update_planes([j], 0.13)
	var n := 0
	for key in ct._bufs:
		n = maxi(n, ct._bufs[key].len)
	check(n >= 10 or not j.alive, "contrail keeps its points (%d, alive %s)" % [n, j.alive])
	check(ct.mesh.get_surface_count() == 1 or not j.alive, "contrail ribbon built")
	j.position = keep
	ct.queue_free()
	# water: wakes build a ribbon, the reflection sky table is filled,
	# plane batches carry a mirrored copy for reflections
	var wk := Wakes.new()
	wk.cam = main.cam
	main.add_child(wk)
	for i in 6:
		wk.track(7, main.cam.global_position + Vector3(0, -main.cam.global_position.y, -200.0 - i * 10.0), 5.0, 3.0, 20.0, 1.0)
		wk._process(0.1)
	check(wk.mesh.get_surface_count() == 1, "ship wake ribbon built")
	wk.queue_free()
	var lut: Image = main.daynight._lut_img
	var lc := lut.get_pixel(8, 4)
	check(lut.get_width() == DayNight.LUT_W and lc.r + lc.g + lc.b > 0.05, "reflection sky table filled (%s)" % lc)
	if main.has_method("test_hook"):
		var errs: Array = await main.test_hook(self)
		for e in errs:
			check(false, e)
	await test_radio(main)
	await test_campaign_run(main)
	await test_flight_feel(main)
	await test_flight_wt(main)
	await test_fixes(main)
	main.queue_free()
	await get_tree().process_frame



## The five fixes after the first phone test: the reticle on the nose's
## gun point, the free look without jerks, real gun rounds, auto-level
## that only levels the wings, a joystick measured in its own ring.
func test_fixes(main: Node) -> void:
	print("[fixes after the phone test]")
	get_tree().root.size = Vector2i(1344, 648)
	await _frames(3)
	var mode0 := FlightTuning.steer_mode
	var follow0 := FlightTuning.follow
	FlightTuning.steer_mode = 1
	main.test_sandbox()
	main.fleet.process_mode = Node.PROCESS_MODE_DISABLED
	var j: Jet = main.jet
	j.invuln = 999.0
	var cam: GameCamera = main.cam
	cam.mode = GameCamera.Mode.CHASE
	var lg := {}
	var mid: Vector2 = cam.get_viewport().get_visible_rect().size * 0.5

	# 1) the reticle = the guns' convergence point ahead of the nose
	_level(j)
	cam.snap_behind(j)
	await _fly(j, Vector2.ZERO, 1.0, lg)
	await get_tree().process_frame
	var nose_pt := j.position + j.forward3() * Combat.CONVERGE
	var rs := cam.unproject_position(j.aim_point)
	print("    1) level: reticle %s, screen centre %s, aim point %.1f m off the nose point" % [rs, mid, j.aim_point.distance_to(nose_pt)])
	check(j.aim_point.distance_to(nose_pt) < 1.0 and absf(Combat.CONVERGE - 350.0) < 51.0, "1) the reticle is the gun convergence point %.0f m ahead of the nose" % Combat.CONVERGE)
	check(rs.distance_to(mid) < 2.0, "1) level flight: the reticle is in the screen centre (%.1f px off)" % rs.distance_to(mid))
	var muzzle := j.position + j.forward3() * 16.0 + j.right() * 4.0
	check(j.gun_dir(muzzle).angle_to(j.aim_point - muzzle) < 0.001, "1) the rounds fly to the reticle's point")
	for fol in [FlightTuning.follow, 3.0]:
		FlightTuning.follow = fol
		_level(j)
		cam.snap_behind(j)
		await _fly(j, _clock(90.0), 1.5, lg)
		await get_tree().process_frame
		var aim_s := cam.unproject_position(j.aim_point)
		var nose_s := cam.unproject_position(j.position + j.forward3() * Combat.CONVERGE)
		print("    1) hard right, camera follow %.1f: reticle %.0f px off the centre, %.2f px off the nose's point" % [fol, aim_s.distance_to(mid), aim_s.distance_to(nose_s)])
		check(aim_s.distance_to(nose_s) < 0.5 and aim_s.distance_to(mid) > 3.0, "1) in a turn (follow %.1f) the reticle moves with the nose, off the centre (%.0f px)" % [fol, aim_s.distance_to(mid)])
	FlightTuning.follow = follow0

	# 2) free look: no jerks, smooth back behind the tail, one side only
	_level(j)
	j.stick_override = Vector2.ZERO
	cam.snap_behind(j)
	await _frames(10)
	var vs: Vector2 = main.get_viewport().get_visible_rect().size
	var c: Controls = main.controls
	var p0 := Vector2(vs.x * 0.75, vs.y * 0.45)
	_touch(p0, true, 3)
	var last := Vector2.INF
	var jump := 0.0
	var behind_frames := 0
	for i in 240:
		var t := i / 60.0
		# a small wiggle, then a long drag (looking straight back) where the
		# finger keeps wobbling
		var off := Vector2(sin(t * 7.0) * vs.y * 0.12, cos(t * 5.0) * vs.y * 0.05) if i < 120 else Vector2(-vs.y * 1.31 + sin(t * 9.0) * vs.y * 0.04, 0.0)
		_drag(p0 + off, 3)
		await get_tree().process_frame
		if cam.is_position_behind(j.position):
			behind_frames += 1
			last = Vector2.INF
			continue
		var sp := cam.unproject_position(j.position)
		if last != Vector2.INF:
			jump = maxf(jump, sp.distance_to(last))
		last = sp
	_touch(p0 + Vector2(-vs.y * 1.31, 0.0), false, 3)
	var back_jump := 0.0
	last = Vector2.INF
	var back_frames := 0
	for i in 3000:
		await get_tree().process_frame
		back_frames += 1
		if cam.look == Vector2.ZERO:
			break
		if cam.is_position_behind(j.position):
			last = Vector2.INF
			continue
		var sp := cam.unproject_position(j.position)
		if last != Vector2.INF:
			back_jump = maxf(back_jump, sp.distance_to(last))
		last = sp
	await _frames(3)
	var ps := cam.unproject_position(j.position)
	print("    2) look: biggest jump %.1f px while the finger wobbles, %.1f px on the way back (%d frames); plane at %s (centre %s), look %s" % [jump, back_jump, back_frames, ps, mid, cam.look])
	check(jump < 10.0 and behind_frames == 0, "2) the free look turns round the plane without jerks, even wobbling at 180 deg (%.1f px a frame)" % jump)
	check(back_jump < 10.0 and cam.look == Vector2.ZERO and absf(ps.x - mid.x) < 2.0, "2) let go: the view comes back behind the tail smoothly (%.1f px a frame)" % back_jump)
	# the look zone is only on the side away from the joystick
	var sides := []
	for right in [false, true]:
		c.stick_right = right
		for x in [vs.x * 0.3, vs.x * 0.7]:
			var tp := Vector2(x, vs.y * 0.22)
			_touch(tp, true, 4)
			await _frames(1)
			sides.append(c._look_index == 4)
			_touch(tp, false, 4)
			await _frames(1)
	c.stick_right = false
	check(sides == [false, true, true, false], "2) the look zone is only the half away from the joystick, for both stick sides %s" % [sides])

	# 3) the rounds: 850 m/s plus the plane's own velocity; a thin short tracer
	_level(j)
	j.speed = 160.0
	main.combat.clear()
	var f := j.forward3()
	main.combat.shoot(j, j.position + f * 16.0, f, j.speed)
	var bv: Vector3 = main.combat.vel[main.combat.n - 1]
	var trail := float(Combat.TRACER_SIZES.size() - 1) * Combat.TRACER_STEP * bv.length()
	print("    3) round: %.0f m/s along the nose (plane %.0f m/s), tracer %.1f m long, dots %.1f-%.1f m" % [bv.dot(f), j.speed, trail, Combat.TRACER_SIZES.min(), Combat.TRACER_SIZES.max()])
	check(absf(Combat.PLAYER_SPEED - 850.0) < 1.0 and absf(bv.dot(f) - (850.0 + j.speed)) < 1.0 and (bv - f * bv.dot(f)).length() < 1.0, "3) a round flies 850 m/s + the plane's speed (%.0f m/s)" % bv.dot(f))
	check(Combat.TRACER_SIZES.max() <= 1.0 and trail < 10.0, "3) the tracer is thin (%.1f m) and short (%.1f m)" % [Combat.TRACER_SIZES.max(), trail])
	main.combat.clear()

	# 4) auto-level rolls the wings only: the nose stays where it was
	var cases := [["dive", _clock(180.0), 1.6], ["climb", _clock(0.0), 1.2], ["turn", _clock(90.0), 2.0], ["down-right", _clock(135.0), 1.5]]
	for cs in cases:
		_level(j)
		j.speed = j.base_speed() * 1.15
		await _fly(j, cs[1], cs[2], lg)
		var g0 := rad_to_deg(asin(clampf(j.forward3().y, -1.0, 1.0)))
		var b0 := rad_to_deg(j.bank_angle())
		await _fly(j, Vector2.ZERO, 0.4, lg)
		var g1 := rad_to_deg(asin(clampf(j.forward3().y, -1.0, 1.0)))
		await _fly(j, Vector2.ZERO, 2.6, lg)
		var g2 := rad_to_deg(asin(clampf(j.forward3().y, -1.0, 1.0)))
		var b2 := rad_to_deg(j.bank_angle())
		print("    4) %s, let go: bank %.0f -> %.1f deg, nose %.1f -> %.1f -> %.1f deg (0 / 0.4 / 3 s)" % [cs[0], b0, b2, g0, g1, g2])
		check(absf(b2) < 3.0, "4) %s: let go, the wings come level (%.1f deg)" % [cs[0], b2])
		check(absf(g2 - g1) < 3.0 and absf(g1 - g0) < 6.0, "4) %s: let go, the nose stays (%.1f -> %.1f deg)" % [cs[0], g0, g2])
		if cs[0] == "dive":
			check(g2 < -20.0, "4) let go in a dive: still diving (%.1f deg)" % g2)
		if cs[0] == "climb":
			check(g2 > 15.0, "4) let go in a climb: still climbing (%.1f deg)" % g2)
	j.stick_override = Vector2.INF

	# 5) the joystick: the deflection is a share of the ring, at any size
	var size0 := FlightTuning.stick_size
	var res := []
	for sz in [0.15, 0.4]:
		FlightTuning.stick_size = sz
		c._layout()
		var r := c.drag_radius
		var row := [snappedf(r, 1.0)]
		for k in [0.45, 0.9, 1.3]:
			var hp: Vector2 = c.button_center("stick")
			_touch(hp, true, 5)
			await _frames(1)
			_drag(hp + Vector2(r * k, 0.0), 5)
			await _frames(1)
			row.append(snappedf(c.deflection().x, 0.01))
			_touch(hp, false, 5)
			await _frames(1)
		res.append(row)
	FlightTuning.stick_size = size0
	c._layout()
	print("    5) joystick [radius px, deflection at 45%% / 90%% / 130%% of the radius]: %s" % [res])
	var ok5 := true
	for row in res:
		ok5 = ok5 and absf(row[1] - 0.5) < 0.02 and absf(row[2] - 1.0) < 0.01 and absf(row[3] - 1.0) < 0.01
	check(ok5 and res[1][0] > res[0][0] * 2.0, "5) full deflection at 90%% of the ring, half halfway, for a small and a big joystick %s" % [res])
	FlightTuning.steer_mode = mode0


## Stage 3: the radio and the dialogue texts. Every line of the
## localization JSON (docs/localization, tools/gen_locale.py) is in the
## locale word for word in both languages; the radio queues lines
## without overlaps, keeps story lines and drops pool lines when busy,
## times them by length, crackles radio_noise lines; the battle's triggers
## and the mission's start / victory / defeat play; the briefing talk.
func test_radio(main: Node) -> void:
	print("[radio and dialogues]")
	var d := Radio.load_data()
	# --- the texts: word for word from the JSON, both languages
	var prev := TranslationServer.get_locale()
	var n_lines := 0
	var missing: Array = []
	for lang in ["uk", "en"]:
		TranslationServer.set_locale(lang)
		for path in DirAccess.get_files_at("res://docs/localization/" + lang):
			if not path.ends_with(".json"):
				continue
			var src: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://docs/localization/%s/%s" % [lang, path]))
			for k: String in src:
				var v: Variant = src[k]
				var tx: Array = [v] if v is String else (v["variants"] if v.has("variants") else [v["text"]])
				for i in tx.size():
					var key := k if (v is String or not v.has("variants")) else "%s.%d" % [k, i + 1]
					n_lines += 1
					if String(TranslationServer.translate(key)) != tx[i]:
						missing.append("%s:%s" % [lang, key])
	TranslationServer.set_locale(prev)
	check(n_lines > 1800 and missing.is_empty(), "all %d lines of the localization JSON are in the locale word for word, uk and en %s" % [n_lines, missing.slice(0, 3)])
	var bad_keys: Array = []
	for k in _dialogue_keys(d):
		if TranslationServer.translate(k) == k:
			bad_keys.append(k)
	for sid in d.get("speakers", {}):
		if sid != "CAPTION" and TranslationServer.translate("C_NAME_" + sid) == "C_NAME_" + sid:
			bad_keys.append("C_NAME_" + sid)
	check(bad_keys.is_empty(), "every dialogue key and speaker name translates %s" % [bad_keys.slice(0, 5)])
	var pool: Dictionary = d.get("pool", {})
	check(pool.size() == 11 and pool.has("enemy_on_tail") and pool.has("player_crashed"), "the common radio pool: 11 triggers (%d)" % pool.size())
	var ms := true
	for id in ["m01", "m02", "m03", "m04"]:
		var mm := Radio.mission(id)
		ms = ms and not mm.get("briefing", []).is_empty() and mm.get("radio", {}).has("start")
	check(ms, "missions 1-4 have their briefing talk and radio")
	var all_m := true
	for i in range(1, 20):
		all_m = all_m and not Radio.mission("m%02d" % i).get("briefing", []).is_empty()
	check(all_m and d.get("cutscenes", {}).size() >= 28 and d.get("korven", {}).size() >= 9 and d.get("lida", {}).size() == 7 and d.get("ratings", {}).size() == 10, "all 19 missions, the cutscenes, Радіо Корвен, Ліда's and Дід's lines are in")
	var city: Dictionary = Radio.mission("m03")["radio"]["bomb_on_city"][0]
	TranslationServer.set_locale("uk")
	var city_lbl := Radio.speaker_label(city)
	TranslationServer.set_locale(prev)
	check(city.get("who", "") == "VARGA" and city.get("noise", false) and city_lbl == "ВАРГА" and Radio.speaker_label({"who": "CAPTION"}) == "", "radio_noise lines crackle, captions have no name: %s" % city_lbl)

	# --- the queue (driven by hand, no battle)
	var rd: Radio = main.radio
	rd.begin("")
	check(is_equal_approx(Radio.duration("Чисто."), 2.0) and is_equal_approx(Radio.duration("x".repeat(60)), 4.0) and is_equal_approx(Radio.duration("x".repeat(200)), 6.0), "on screen ~1 s per 15 letters, 2..6 s")
	rd.say_lines(Radio.mission("m02")["radio"]["victory"])
	check(rd.say_pool("player_kill", ["DED"]) == "", "a pool line is dropped while the radio is busy")
	var shown: Array = []
	var overlap := false
	var on := 0.0
	for i in 200:
		var before: Dictionary = rd.cur
		rd._process(0.05)
		if not rd.cur.is_empty() and rd.cur != before:
			if not before.is_empty():
				overlap = true # a new line with no gap after the old one
			shown.append(rd.cur["text"])
		if not rd.cur.is_empty():
			on += 0.05
	check(shown == ["m02.radio.victory", "m02.radio.victory_2"] and not overlap, "story lines play in order, one at a time, a gap between %s" % [shown])
	var want_on := Radio.duration(tr("m02.radio.victory")) + Radio.duration(tr("m02.radio.victory_2"))
	check(absf(on - want_on) < 0.2, "each stays its time (%.1f s of %.1f)" % [on, want_on])
	var last := ""
	var rep := false
	for i in 30:
		rd.clear()
		var k := rd.say_pool("player_kill", ["DED"])
		rep = rep or k == last
		last = k
	check(not rep, "a pool line never repeats twice in a row")
	rd.clear()
	rd.hold = true
	rd.say_lines(Radio.mission("m01")["radio"]["start"])
	rd._process(0.5)
	check(rd.cur.is_empty(), "the radio waits through the countdown")
	rd.hold = false
	rd.clear()

	# --- in a mission
	main.start_campaign("m02")
	main.match_rules.countdown = 0.0
	await _frames(4)
	check(rd.mission_id == "m02" and (rd.played.has("m02.radio.start") or str(rd.cur.get("text", "")) == "m02.radio.start"), "mission 2 starts with Дід on the radio")
	var foe: Jet = null
	for pl: Jet in main.fleet.planes:
		if pl.team != main.jet.team:
			foe = pl
			break
	if foe == null:
		foe = main.fleet.spawn_bot(1, 0.5, BotBrain.DOGFIGHTER, main.jet.position + Vector3(0, 0, 400), 0.0)
	rd.clear()
	rd.on_plane_killed(foe, main.jet)
	var kq: String = rd.queue[0]["text"] if not rd.queue.is_empty() else ""
	check(kq.begins_with("common.player_kill."), "a kill: Дід or Пельмень says so (%s)" % kq)
	# an enemy close behind, nose on the player
	var me: Jet = main.jet
	foe.position = me.position - me.forward3() * 300.0
	foe.set_attitude(me.yaw, 0.0)
	var behind := rd.on_tail(foe)
	foe.position = me.position + me.forward3() * 300.0
	check(behind and not rd.on_tail(foe), "an enemy on the tail is seen (and one ahead is not)")
	# the end: the victory talk plays before the result screen
	rd.clear()
	rd.on_campaign_event("victory")
	check(rd.story_busy() and rd.queue.size() == 2, "victory: the mission's two lines queue up")
	var cr: CampaignRun = main.campaign
	cr.result = "done"
	cr._end_t = 0.01
	cr.update(0.1)
	check(cr.active, "the mission end waits for the radio's story lines")
	cr.result = ""
	rd.clear()
	# defeat with no line of the mission's own: the pool's
	rd.mission_id = "m01"
	rd.on_campaign_event("defeat")
	check(not rd.queue.is_empty() and str(rd.queue[0]["text"]).begins_with("common.mission_failed"), "a defeat with no line of its own: «Відбій. Повертаємось...»")
	rd.clear()
	rd.queue.append({"who": "DED", "text": "common.player_hit.ded.1", "story": false})
	rd.on_player_died()
	var crash_ok := rd.queue.size() == 1 and str(rd.queue[0]["text"]).begins_with("common.player_crashed")
	check(crash_ok or not rd.allies_alive().has("PELMEN"), "shot down: Пельмень calls «Іній?!», the chatter is dropped")
	main.campaign.stop()
	main.match_rules.running = false
	rd.end()

	# --- the briefing talk
	var ui: CampaignUI = main.campaign_ui
	ui.show_page("briefing", {"mission": Campaign.mission("m01")})
	ui.queue_redraw()
	await _frames(2)
	var nl: int = ui.talk_lines().size()
	var ok_talk := nl == 4 and ui.talk_i == 0
	for i in nl:
		ui.queue_redraw()
		await _frames(1)
		var nb: Array = ui._buttons.filter(func(b: Array) -> bool: return b[1] == "C_TALK_NEXT")
		if nb.is_empty():
			ok_talk = false
			break
		nb[0][2].call()
	ui.queue_redraw()
	await _frames(1)
	var again: Array = ui._buttons.filter(func(b: Array) -> bool: return b[1] == "C_TALK")
	check(ok_talk and ui.talk_i == nl and again.size() == 1, "briefing: the talk goes line by line (%d), then a TALK button replays it" % nl)
	ui.close()


## Every locale key the dialogue data names.
func _dialogue_keys(v: Variant) -> Array:
	var out: Array = []
	if v is Dictionary:
		for k in v:
			if k in ["who", "noise", "speakers"]:
				continue
			out += _dialogue_keys(v[k])
	elif v is Array:
		for x in v:
			out += _dialogue_keys(x)
	elif v is String and (v.contains(".") or v.begins_with("C_")):
		out.append(v)
	return out

func _test_village_rail(world: MountainWorld, rail: MountainWorld.Rail) -> void:
	check(rail.get_node_or_null("HillsideHalt") != null, "hillside platform accompanies the railway")
	check(world.villages != null and world.villages.sites.size() >= 25, "valley hamlets distributed between landmarks")
	var safe_lots := world.villages.houses.size() >= 150
	var reserved := PackedVector2Array()
	for site in MapGrid.points():
		reserved.append(MapGrid.to_world(site["grid"],32000.0))
	for lot in world.villages.houses:
		safe_lots = safe_lots and not world.is_water(lot.x,lot.z) and world.grove(lot.x,lot.z) <= .35
		for marker in reserved:
			safe_lots = safe_lots and Vector2(lot.x,lot.z).distance_squared_to(marker) > 900.*900.
	check(safe_lots, "cottage plots stay on open ground outside authored sites")
	var corners := {}
	for pos in world.cloud_banks():
		if minf(absf(pos.x),absf(pos.z)) > 24000.:
			corners[Vector2(signf(pos.x),signf(pos.z))] = true
	check(corners.size()==4, "painted clouds reach every corner of the flight map")
	var centre := rail.global_position
	var clear := true
	for z in range(-400,401,8):
		for x in [-10,0,10]:
			var p := centre + Vector3(x,0,z)
			clear = clear and absf(world.height(p.x,p.z)-centre.y) < 0.8 and world.forest.density(p.x,p.z) == 0.0
	check(clear, "rail bed stays level and clear of trees between portals")
	var saved := rail.phase
	for direction in [0,1]:
		var sign_z := 1 if direction == 0 else -1
		var end := centre + Vector3.BACK * sign_z * (rail.HALF+83)
		check(world.height(end.x,end.z) > end.y+22, "slope hides cars before they leave the tunnel")
		rail.phase = direction * rail.PASS + rail.HALF + 125.0
		rail._place_train()
		var fits := rail.cars.size() == 6
		for i in rail.cars.size():
			var car := rail.cars[i]
			var bounds := car.get_aabb()
			fits = fits and car.visible and bounds.size.x < 22 and bounds.end.y < 23
			fits = fits and is_equal_approx(car.position.z, -sign_z*i*rail.SPACING)
		check(fits, "train keeps spacing and clears the arch")
		check(rail.cars[1].mesh == (rail.coach if direction == 0 else rail.wagon), "correct consist for direction")
		rail.phase = direction * rail.PASS
		rail._place_train()
		check(rail.cars.all(func(car): return not car.visible), "train changes out of sight")
	rail.phase = saved
	rail._place_train()
