class_name GroundForces
extends Node3D
## The winter front's ground war in the river valley (MountainWorld): each
## side has a front line of tanks and dug-in infantry, a howitzer battery,
## flak guns, a depot and a supply convoy driving the valley road. Every
## unit is a Bases.Structure (bullets, AI attackers, BASE STRIKE score, the
## minimap and the kill feed all work unchanged); flak guns shoot at planes
## through Bases. Tanks and howitzers trade fire across the front (just for
## show, nobody gets hurt by it), turrets track their targets, the convoy
## drives back and forth, wrecks burn.
## Drawn as MultiMeshes (VoxelUnit meshes, fine near / coarse far) with
## per-instance team, hit flash and wreck darkening; culled per unit.

## VoxelUnit kind -> Bases structure kind.
const BKIND := {"tank_m": Bases.TANK, "tank_h": Bases.HEAVY_TANK, "truck": Bases.TRUCK, "jeep": Bases.JEEP,
	"infantry": Bases.INFANTRY, "howitzer": Bases.HOWITZER, "flak": Bases.AA}
const LOD_FAR := 420.0
const VIEW_FAR := 7500.0
const ROAD_OFF := 380.0 # the road runs this far from the river's centre line
const CONVOY_SPEED := 13.0
## Team palettes: [CAMO_A, CAMO_B, DARK, STEEL, CANVAS, WHEEL, SKIN, UNIFORM,
## GLASS, HELMET, SAND, EXHAUST, WOOD, LIGHT] - light greys / dark greys.
const PAL := [
	[Color(0.5, 0.52, 0.55), Color(0.27, 0.28, 0.3), Color(0.09, 0.09, 0.1), Color(0.2, 0.21, 0.22), Color(0.6, 0.6, 0.58),
		Color(0.12, 0.12, 0.13), Color(0.62, 0.5, 0.42), Color(0.38, 0.39, 0.41), Color(0.12, 0.16, 0.18), Color(0.3, 0.31, 0.32),
		Color(0.5, 0.49, 0.47), Color(0.12, 0.1, 0.09), Color(0.29, 0.28, 0.27), Color(0.95, 0.9, 0.65)],
	[Color(0.3, 0.31, 0.33), Color(0.1, 0.1, 0.11), Color(0.07, 0.07, 0.08), Color(0.18, 0.19, 0.2), Color(0.42, 0.42, 0.4),
		Color(0.1, 0.1, 0.11), Color(0.62, 0.5, 0.42), Color(0.22, 0.22, 0.23), Color(0.12, 0.16, 0.18), Color(0.15, 0.15, 0.16),
		Color(0.42, 0.41, 0.39), Color(0.12, 0.1, 0.09), Color(0.2, 0.2, 0.2), Color(0.95, 0.9, 0.65)],
]


class Unit extends Bases.Structure:
	var uk := "tank_m"
	var ki := 0 # index in VoxelUnit.KINDS
	var yaw := 0.0
	var xf := Transform3D()
	var turret := 0.0 # turret yaw relative to the hull
	var pitch := 0.0
	var aim_yaw := 0.0
	var aim_pitch := 0.0
	var flash := 0.0
	var wreck := 0.0
	var smoke_t := 0.0
	var convoy := false
	var road_a := 0.0
	var dir := 1.0
	var a0 := 0.0
	var a1 := 0.0
	var gun_cd := 0.0
	var front := false

	func take_damage(d: float, src: Object) -> void:
		if active:
			flash = 1.0
		super(d, src)


var units: Array[Unit] = []
var bases: Bases
var mw: MountainWorld
var fx: Fx
var rng := RandomNumberGenerator.new()
var _mat: ShaderMaterial
var _omat: ShaderMaterial
## [kind][lod] -> {"mm": [MultiMeshInstance3D per part], "ol": [outline MMIs body, turret]}
var _draw: Array = []
var _shadows: Array[MultiMeshInstance3D] = [] # per kind: soft footprint
var _impacts: Array = [] # [time_left, Vector3 pos, scale]
var _smoke_t := 0.0
var _built := false


func clear() -> void:
	units.clear()
	_impacts.clear()
	_built = false
	visible = false


func _ensure_draw() -> void:
	if not _draw.is_empty():
		return
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://shaders/voxel_unit.gdshader")
	for t in 2:
		var pv := PackedVector3Array()
		for i in 16:
			var c: Color = PAL[t][mini(i, PAL[t].size() - 1)]
			pv.append(Vector3(c.r, c.g, c.b))
		_mat.set_shader_parameter("pal" if t == 0 else "pal2", pv)
	_omat = ShaderMaterial.new()
	_omat.shader = preload("res://shaders/voxel_outline.gdshader")
	_omat.set_shader_parameter("model_scale", VoxelUnit.SCALE)
	_omat.set_shader_parameter("depth_push", 0.4)
	for k: String in VoxelUnit.KINDS:
		var per: Array = []
		for lo in [false, true]:
			var ms := VoxelUnit.meshes(k, lo)
			var d := {"mm": [], "ol": []}
			for p in VoxelUnit.PARTS:
				d["mm"].append(_mmi(ms[p], _mat))
				if p != VoxelUnit.GUN:
					d["ol"].append(_mmi(ms[p], _omat))
			per.append(d)
		_draw.append(per)
		# footprint quad in model metres (the unit's xf scales it)
		var c: Dictionary = VoxelUnit.CFG[k]
		var lo3: Vector3 = c["lo"]
		var hi3: Vector3 = c["hi"]
		var pm := PlaneMesh.new()
		pm.size = Vector2(hi3.x - lo3.x, (hi3.z - lo3.z) * 0.92) * 1.15
		pm.center_offset = Vector3((hi3.x + lo3.x) * 0.5, 0.06, (hi3.z + lo3.z) * 0.5)
		var smat := ShaderMaterial.new()
		smat.shader = preload("res://shaders/unit_shadow.gdshader")
		var smi := _mmi(pm, smat)
		smi.sorting_offset = -50.0
		_shadows.append(smi)


func _mmi(mesh: Mesh, mat: Material) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-1e5, -1e4, -1e5), Vector3(2e5, 2e4, 2e5))
	add_child(mi)
	return mi


# ------------------------------------------------------------ layout

## Valley side of a team: team 0 holds the a < 0 half (south, +Z), team 1 a > 0.
static func side(team: int) -> float:
	return -1.0 if team == 0 else 1.0


func _ground_xf(p: Vector2, yaw: float) -> Transform3D:
	var e := 6.0
	var hl := mw.height(p.x - e, p.y)
	var hr := mw.height(p.x + e, p.y)
	var hb := mw.height(p.x, p.y - e)
	var hf := mw.height(p.x, p.y + e)
	var up := Vector3(hl - hr, 2.0 * e, hb - hf).normalized()
	var fw := Basis(Vector3.UP, yaw) * Vector3(0, 0, -1)
	var rt := fw.cross(up).normalized()
	fw = up.cross(rt).normalized()
	var b := Basis(rt, up, -fw).scaled(Vector3.ONE * VoxelUnit.SCALE)
	return Transform3D(b, Vector3(p.x, mw.height(p.x, p.y) - 0.3, p.y))


static func _yaw_to(d: Vector2) -> float:
	return atan2(-d.x, -d.y)


## A dry, gentle spot near valley coordinates (a, c from the river), or null.
func _spot(a: float, c: float) -> Variant:
	for tr in 8:
		var aa := a + rng.randf_range(-60, 60) * tr
		var cc := c + rng.randf_range(-60, 60) * tr
		var p := mw.valley_point(aa, mw.river_c(aa) + cc)
		var h := mw.height(p.x, p.y)
		if h < MountainWorld.WATER_Y + 6.0:
			continue
		var slope := absf(mw.height(p.x + 20, p.y) - h) + absf(mw.height(p.x, p.y + 20) - h)
		if slope < 9.0:
			return p
	return null


func _add_unit(team: int, k: String, p: Vector2, yaw: float) -> Unit:
	var u := Unit.new()
	u.uk = k
	u.ki = VoxelUnit.KINDS.find(k)
	u.kind = BKIND[k]
	u.team = team
	u.bases = bases
	u.hp = Bases.HP[u.kind] if k != "flak" else 18.0
	u.max_hp = u.hp
	u.yaw = yaw
	u.fire_cd = rng.randf_range(0.5, 2.0)
	u.gun_cd = rng.randf_range(2.0, 10.0)
	u.aim_yaw = 0.0
	u.pitch = 0.35 if k == "howitzer" else (0.6 if k == "flak" else 0.0)
	u.aim_pitch = u.pitch
	u.turret = rng.randf_range(-0.3, 0.3) if k == "flak" else 0.0
	_place(u, p)
	bases.structures.append(u)
	units.append(u)
	return u


func _place(u: Unit, p: Vector2) -> void:
	u.xf = _ground_xf(p, u.yaw)
	var c: Dictionary = VoxelUnit.CFG[u.uk]
	var r: float = float(c["r"]) * VoxelUnit.SCALE
	var top: float = (c["hi"] as Vector3).y * VoxelUnit.SCALE
	u.pos = u.xf.origin + Vector3(0, top * 0.6, 0)
	u.box = AABB(u.xf.origin - Vector3(r, 0, r), Vector3(r * 2.0, top, r * 2.0))


func _facing(team: int) -> float:
	var d := MountainWorld.AX * -side(team) # towards the enemy (along the valley)
	return _yaw_to(d)


## Both sides' ground forces along the valley.
func build(p_mw: MountainWorld, seed_v: int) -> void:
	mw = p_mw
	rng.seed = seed_v * 31 + 7
	_ensure_draw()
	units.clear()
	_impacts.clear()
	visible = true
	for team in 2:
		var s := side(team)
		var face := _facing(team)
		# front line: tanks, infantry dug in ahead of them
		var tanks := ["tank_m", "tank_h", "tank_m", "tank_h", "tank_m"]
		var cs := [-1050.0, -700.0, 480.0, 820.0, 1180.0]
		for i in tanks.size():
			var p = _spot(s * rng.randf_range(1350, 1650), cs[i])
			if p != null:
				_add_unit(team, tanks[i], p, face + rng.randf_range(-0.25, 0.25)).front = true
		for c in [-900.0, -560.0, 420.0, 700.0, 1000.0]:
			var p = _spot(s * rng.randf_range(1050, 1200), c)
			if p != null:
				_add_unit(team, "infantry", p, face + rng.randf_range(-0.2, 0.2)).front = true
		# howitzer battery
		var bp = _spot(s * 3200.0, 650.0)
		if bp != null:
			for i in 3:
				var off := Vector2(-MountainWorld.AX.y, MountainWorld.AX.x) * (i - 1) * 110.0
				var q: Vector2 = bp + off
				if mw.height(q.x, q.y) > MountainWorld.WATER_Y + 6.0:
					_add_unit(team, "howitzer", q, face + rng.randf_range(-0.1, 0.1))
		# flak around the battery and the depot
		for ac in [[3000.0, -520.0], [3450.0, 980.0], [5200.0, -620.0], [5650.0, 700.0]]:
			var p = _spot(s * ac[0], ac[1])
			if p != null:
				_add_unit(team, "flak", p, face)
		# depot: parked trucks and jeeps, a heavy tank on guard
		var dp = _spot(s * 5600.0, 520.0)
		if dp != null:
			bases.centers[team] = Vector3(dp.x, 0, dp.y)
			var row := Vector2(-MountainWorld.AX.y, MountainWorld.AX.x)
			var park := ["truck", "truck", "jeep", "truck", "jeep", "tank_h"]
			for i in park.size():
				var q: Vector2 = dp + row * (i - 2.5) * 62.0 + MountainWorld.AX * rng.randf_range(-10, 10)
				if mw.height(q.x, q.y) > MountainWorld.WATER_Y + 6.0:
					_add_unit(team, park[i], q, face + PI * 0.5 + rng.randf_range(-0.15, 0.15))
		# supply convoy on the road: jeep in front, trucks, a tank at the back
		var col := ["jeep", "truck", "truck", "truck", "truck", "tank_m"]
		var a0 := s * 7800.0
		var a1 := s * 2300.0
		var lead := lerpf(a0, a1, rng.randf_range(0.25, 0.75))
		for i in col.size():
			var u := _add_unit(team, col[i], _road(lead), face)
			u.convoy = true
			u.a0 = a0
			u.a1 = a1
			u.dir = signf(a1 - a0)
			u.road_a = lead - u.dir * i * 75.0
			_drive(u, 0.0)
	_built = true


func _road(a: float) -> Vector2:
	return mw.valley_point(a, mw.river_c(a) + ROAD_OFF)


func _drive(u: Unit, delta: float) -> void:
	u.road_a += u.dir * CONVOY_SPEED * delta
	var lo := minf(u.a0, u.a1)
	var hi := maxf(u.a0, u.a1)
	if u.road_a > hi:
		u.road_a = hi
		u.dir = -1.0
	elif u.road_a < lo:
		u.road_a = lo
		u.dir = 1.0
	var p := _road(u.road_a)
	var q := _road(u.road_a + u.dir * 8.0)
	u.yaw = lerp_angle(u.yaw, _yaw_to(q - p), 1.0 if delta == 0.0 else clampf(delta * 1.5, 0.0, 1.0))
	_place(u, p)


func alive(team: int) -> int:
	var n := 0
	for u in units:
		if u.active and u.team == team:
			n += 1
	return n


# ------------------------------------------------------------ simulation

func _process(delta: float) -> void:
	if not _built or not visible:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var cp := cam.global_position
	var fleet: Fleet = bases.fleet if bases != null else null
	for u in units:
		u.flash = maxf(0.0, u.flash - delta * 6.0)
		if not u.active:
			if u.wreck == 0.0:
				_wrecked(u)
			u.smoke_t -= delta
			continue
		if u.convoy:
			_drive(u, delta)
		match u.uk:
			"flak":
				_aim_flak(u, fleet, delta)
			"tank_m", "tank_h", "howitzer":
				_artillery(u, cp, delta)
		u.turret = rotate_toward(u.turret, u.aim_yaw, delta * 0.9)
		u.pitch = move_toward(u.pitch, u.aim_pitch, delta * 0.6)
	# shells landing on the far side
	for i in range(_impacts.size() - 1, -1, -1):
		_impacts[i][0] -= delta
		if _impacts[i][0] <= 0.0:
			var at: Vector3 = _impacts[i][1]
			if fx != null and at.distance_to(cp) < 5000.0:
				fx.explosion(at, _impacts[i][2])
				Sfx.play_at("explode", at, -6.0)
			_impacts.remove_at(i)
	# burning wrecks
	_smoke_t -= delta
	if _smoke_t <= 0.0 and fx != null:
		_smoke_t = 0.15
		for u in units:
			if u.active and u.convoy and rng.randf() < 0.5 and u.pos.distance_to(cp) < 2500.0:
				# snow dust kicked up behind the convoy: easy to spot from the air
				var back := u.xf.origin + u.xf.basis.z.normalized() * 14.0 + Vector3(0, 2.0, 0)
				fx.spawn(back + Vector3(rng.randf_range(-4, 4), 0, rng.randf_range(-4, 4)), Vector3(0, 3, 0), rng.randf_range(1.0, 1.8), rng.randf_range(2.5, 4.0), Fx.MIST)
			if not u.active and u.smoke_t > 0.0 and u.pos.distance_to(cp) < 2500.0:
				var top := u.xf.origin + Vector3(0, 6.0, 0)
				fx.spawn(top + Vector3(rng.randf_range(-4, 4), 0, rng.randf_range(-4, 4)), Vector3(5, 13, 3), rng.randf_range(1.6, 2.8), rng.randf_range(2.5, 4.0), Fx.SMOKE)
				if rng.randf() < 0.4:
					fx.spawn(top, Vector3(0, 9, 0), 0.4, 2.2, Fx.FIRE)
	# after every camera move this frame (debug views set it deferred too)
	_render.call_deferred(cam)


func _wrecked(u: Unit) -> void:
	u.wreck = 1.0
	u.smoke_t = 70.0
	u.turret += rng.randf_range(-0.8, 0.8)
	u.pitch = -0.08 if u.uk != "flak" else 0.15
	u.aim_yaw = u.turret
	u.aim_pitch = u.pitch


## Flak follows the nearest enemy plane in range, idles with a slow sweep.
func _aim_flak(u: Unit, fleet: Fleet, delta: float) -> void:
	var best: Jet = null
	var bd := 1500.0
	if fleet != null:
		for j in fleet.planes:
			if j.alive and j.team != u.team:
				var d := j.position.distance_to(u.pos)
				if d < bd:
					bd = d
					best = j
	if best == null:
		u.aim_yaw = u.turret + delta * 0.15
		u.aim_pitch = 0.75
		return
	var to := best.position - u.pos
	var local := u.xf.basis.orthonormalized().inverse() * to
	u.aim_yaw = atan2(-local.x, -local.z)
	u.aim_pitch = clampf(atan2(local.y, Vector2(local.x, local.z).length()), 0.1, 1.35)


## Tanks and howitzers fire across the front now and then (show only).
func _artillery(u: Unit, cp: Vector3, delta: float) -> void:
	u.gun_cd -= delta
	if u.gun_cd > 0.0:
		return
	var how := u.uk == "howitzer"
	u.gun_cd = rng.randf_range(7.0, 13.0) if how else rng.randf_range(6.0, 15.0)
	if not how and not u.front:
		return
	# a target on the enemy's front line
	var tgt: Unit = null
	var tries := 0
	while tgt == null and tries < 6:
		tries += 1
		var c: Unit = units[rng.randi() % units.size()]
		if c.team != u.team and c.front and c.active:
			tgt = c
	if tgt == null:
		return
	var to := tgt.xf.origin - u.xf.origin
	var local := u.xf.basis.orthonormalized().inverse() * to
	if not how:
		u.aim_yaw = clampf(atan2(-local.x, -local.z), -1.2, 1.2)
	if u.pos.distance_to(cp) > 4500.0 and tgt.pos.distance_to(cp) > 4500.0:
		return
	var m := muzzle(u)
	if fx != null and m.distance_to(cp) < 4500.0:
		fx.muzzle(m)
		fx.smoke(m, 3)
		Sfx.play_at("explode", m, -12.0)
	var miss := Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)) * (90.0 if how else 40.0)
	var at := tgt.xf.origin + miss
	at.y = mw.height(at.x, at.z) + 2.0
	_impacts.append([2.6 if how else 0.9, at, 0.7 if how else 0.4])


## World position of a unit's muzzle.
func muzzle(u: Unit) -> Vector3:
	var c: Dictionary = VoxelUnit.CFG[u.uk]
	return _part_xf(u, VoxelUnit.GUN) * (c["muzzle"] as Vector3)


func _part_xf(u: Unit, p: int) -> Transform3D:
	if p == VoxelUnit.BODY:
		return u.xf
	var c: Dictionary = VoxelUnit.CFG[u.uk]
	var t: Vector3 = c["t"]
	var x := u.xf * Transform3D(Basis(Vector3.UP, u.turret), t) * Transform3D(Basis.IDENTITY, -t)
	if u.wreck > 0.0 and u.uk.begins_with("tank"):
		# turret blown askew
		x = x * Transform3D(Basis(Vector3(1, 0, 0.4).normalized(), 0.12), Vector3(0, 0.25, 0))
	if p == VoxelUnit.TURRET:
		return x
	var g: Vector3 = c["g"]
	return x * Transform3D(Basis(Vector3.RIGHT, u.pitch), g) * Transform3D(Basis.IDENTITY, -g)


# ------------------------------------------------------------ drawing

## MultiMesh buffer (TRANSFORM_3D + custom data) for up to `cap` instances.
static func _pack(xs: Array, cus: Array, cap: int) -> PackedFloat32Array:
	var buf := PackedFloat32Array()
	buf.resize(cap * 16)
	for i in xs.size():
		var x: Transform3D = xs[i]
		var cu: Color = cus[i]
		var o := i * 16
		var b := x.basis
		buf[o] = b.x.x
		buf[o + 1] = b.y.x
		buf[o + 2] = b.z.x
		buf[o + 3] = x.origin.x
		buf[o + 4] = b.x.y
		buf[o + 5] = b.y.y
		buf[o + 6] = b.z.y
		buf[o + 7] = x.origin.y
		buf[o + 8] = b.x.z
		buf[o + 9] = b.y.z
		buf[o + 10] = b.z.z
		buf[o + 11] = x.origin.z
		buf[o + 12] = cu.r
		buf[o + 13] = cu.g
		buf[o + 14] = cu.b
		buf[o + 15] = cu.a
	return buf


func _render(cam: Camera3D) -> void:
	var cp := cam.global_position
	var planes := cam.get_frustum()
	var nk := VoxelUnit.KINDS.size()
	var cap: Array[int] = []
	cap.resize(nk)
	# per kind, per lod: [xforms body, turret, gun], custom
	var xs: Array = []
	var cus: Array = []
	for b in nk * 2:
		xs.append([[], [], []])
		cus.append([])
	for u in units:
		cap[u.ki] += 1
		var dist := u.xf.origin.distance_to(cp)
		if dist > VIEW_FAR:
			continue
		var r: float = float(VoxelUnit.CFG[u.uk]["r"]) * VoxelUnit.SCALE * 1.6
		var inside := true
		for pl in planes:
			if pl.distance_to(u.xf.origin) > r:
				inside = false
				break
		if not inside:
			continue
		var bk := u.ki * 2 + (1 if dist > LOD_FAR else 0)
		for p in VoxelUnit.PARTS:
			xs[bk][p].append(_part_xf(u, p))
		cus[bk].append(Color(float(u.team), u.flash, u.wreck, 0.0))
	for ki in nk:
		var sx: Array = xs[ki * 2][0] + xs[ki * 2 + 1][0]
		var scu: Array = cus[ki * 2] + cus[ki * 2 + 1]
		var sm: MultiMesh = _shadows[ki].multimesh
		if sm.instance_count != cap[ki]:
			sm.instance_count = cap[ki]
		if not sx.is_empty():
			sm.buffer = _pack(sx, scu, cap[ki])
		sm.visible_instance_count = sx.size()
		_shadows[ki].visible = not sx.is_empty()
		for lod in 2:
			var d: Dictionary = _draw[ki][lod]
			var bk := ki * 2 + lod
			var n: int = cus[bk].size()
			for p in VoxelUnit.PARTS:
				var mm: MultiMesh = d["mm"][p].multimesh
				var om: MultiMesh = d["ol"][p].multimesh if p < 2 else null
				if mm.instance_count != cap[ki]:
					mm.instance_count = cap[ki]
					if om != null:
						om.instance_count = cap[ki]
				if n > 0:
					var buf := _pack(xs[bk][p], cus[bk], cap[ki])
					mm.buffer = buf
					if om != null:
						om.buffer = buf
				mm.visible_instance_count = n
				d["mm"][p].visible = n > 0 # no empty draw calls
				if om != null:
					om.visible_instance_count = n
					d["ol"][p].visible = n > 0
