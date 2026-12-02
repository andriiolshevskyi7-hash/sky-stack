class_name MountainWorld
extends Node3D
## The winter mountain map's world (replaces the islands, city and the
## volumetric clouds while active): a heightmap of snowy ridges around a
## river valley (shaders/mountain_terrain.gdshader), the river
## (shaders/mountain_water.gdshader) and painted cumulus made of lit sphere
## puffs (shaders/cloud_puff.gdshader). height() is the ground under a point
## for collisions and the AI. The heightmaps are baked offline with droplet
## erosion (tools/bake_mountains.gd -> assets/terrain); a map without a baked
## one is generated (no erosion) and cached in user://cache.

const VERSION := 4
const SIZE := 36000.0
const HN := 1024 # heightmap texels: the shader's normals and shadows
const MESH_N := 512 # terrain mesh quads per side
const WATER_Y := 60.0
## Valley axis (the river runs along it, towards the sun's azimuth).
const AX := Vector2(-0.5667, -0.8239)

var hmap := PackedFloat32Array()
var terrain: MeshInstance3D
var water: MeshInstance3D
var clouds: MultiMeshInstance3D
var tmat: ShaderMaterial
var _seed := -1
## Coastline x (world units): ocean west of it (the map's left side as the
## blue team flies), none when <= -SIZE.
var coast_x := -1e9
var _built_key := ""


func build(p_seed: int, p_coast_x: float = -1e9) -> void:
	var key := "%d:%d" % [p_seed, int(p_coast_x)]
	if key == _built_key:
		return
	_built_key = key
	_seed = p_seed
	coast_x = p_coast_x
	var t0 := Time.get_ticks_msec()
	_load_or_make_heightmap()
	var img := Image.create_from_data(HN, HN, false, Image.FORMAT_RF, hmap.to_byte_array())
	var ht := ImageTexture.create_from_image(img)
	if terrain == null:
		terrain = MeshInstance3D.new()
		terrain.name = "MountainTerrain"
		var pm := PlaneMesh.new()
		pm.size = Vector2(SIZE, SIZE)
		pm.subdivide_width = MESH_N - 1
		pm.subdivide_depth = MESH_N - 1
		terrain.mesh = pm
		tmat = ShaderMaterial.new()
		tmat.shader = preload("res://shaders/mountain_terrain.gdshader")
		# (the autoload looked up at run time: the offline bake tool loads this
		# script without autoloads)
		tmat.set_shader_parameter("detail", get_node("/root/Stacks").water_nrm_tex)
		tmat.set_shader_parameter("size", SIZE)
		tmat.set_shader_parameter("hn", float(HN))
		tmat.set_shader_parameter("snowline", 1150.0)
		tmat.set_shader_parameter("fields_h", 330.0)
		tmat.set_shader_parameter("k", 1.3)
		tmat.set_shader_parameter("top_h", 4800.0)
		tmat.set_shader_parameter("winter", true)
		terrain.material_override = tmat
		terrain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		terrain.custom_aabb = AABB(Vector3(-SIZE, -200, -SIZE), Vector3(SIZE * 2, 6000, SIZE * 2))
		add_child(terrain)
		water = MeshInstance3D.new()
		water.name = "River"
		var wm := PlaneMesh.new()
		wm.size = Vector2(SIZE, SIZE)
		water.mesh = wm
		water.position.y = WATER_Y
		var wmat := ShaderMaterial.new()
		wmat.shader = preload("res://shaders/mountain_water.gdshader")
		water.material_override = wmat
		water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(water)
	tmat.set_shader_parameter("hmap", ht)
	var wm: ShaderMaterial = water.material_override
	wm.set_shader_parameter("hmap", ht)
	wm.set_shader_parameter("size", SIZE)
	wm.set_shader_parameter("water_y", WATER_Y)
	_build_clouds()
	print("MountainWorld: built in %d ms" % (Time.get_ticks_msec() - t0))


# ------------------------------------------------------------ heightmap

func river_c(a: float) -> float:
	return 1500.0 * sin(a / 3400.0) + 600.0 * sin(a / 1150.0 + 1.0)


## World point from valley coordinates (a along the river, c across it).
func valley_point(a: float, c: float) -> Vector2:
	return AX * a + Vector2(-AX.y, AX.x) * c


func bake_key() -> String:
	return "mountains_v%d_%d%s" % [VERSION, _seed, "" if coast_x <= -SIZE else "_c%d" % int(-coast_x)]


static func asset_path(key: String) -> String:
	return "res://assets/terrain/%s.res" % key


func _load_or_make_heightmap() -> void:
	var key := bake_key()
	if ResourceLoader.exists(asset_path(key)):
		var img = load(asset_path(key))
		if img is Image and img.get_width() == HN:
			hmap = img.get_data().to_float32_array()
			return
	var path := "user://cache/%s.bin" % key
	if FileAccess.file_exists(path):
		var f := FileAccess.open(path, FileAccess.READ)
		if f != null:
			var b := f.get_buffer(HN * HN * 4)
			if b.size() == HN * HN * 4:
				hmap = b.to_float32_array()
				return
	hmap = shape(base_heights(_seed))
	DirAccess.make_dir_recursive_absolute("user://cache")
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_buffer(hmap.to_byte_array())


static func _mass_noise(sd: int) -> Image:
	var mn := FastNoiseLite.new()
	mn.seed = sd + 5
	mn.frequency = 1.0 / 340.0
	mn.fractal_octaves = 2
	return mn.get_image(HN, HN)


## The mountains alone (no valley, river or sea): broad massifs carved by
## warped ridges into sharp crests and pyramidal peaks.
static func base_heights(sd: int) -> PackedFloat32Array:
	var rn := FastNoiseLite.new()
	rn.seed = sd
	rn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	rn.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	rn.fractal_octaves = 6
	rn.frequency = 1.0 / 230.0
	rn.domain_warp_enabled = true
	rn.domain_warp_amplitude = 30.0
	rn.domain_warp_frequency = 1.0 / 300.0
	var ri := rn.get_image(HN, HN)
	var mi := _mass_noise(sd)
	var h := PackedFloat32Array()
	h.resize(HN * HN)
	for y in HN:
		for x in HN:
			var r := ri.get_pixel(x, y).r
			var m := mi.get_pixel(x, y).r
			h[y * HN + x] = 4400.0 * (0.22 + 0.78 * m * m) * pow(r, 1.7)
	return h


## The valley with its river (and the sea on a coast map) laid over the
## mountains: the floor flattens, the slopes rise out of it.
func shape(base: PackedFloat32Array) -> PackedFloat32Array:
	var mi := _mass_noise(_seed)
	var out := PackedFloat32Array()
	out.resize(HN * HN)
	for y in HN:
		for x in HN:
			var wx := (x + 0.5) / HN * SIZE - SIZE * 0.5
			var wz := (y + 0.5) / HN * SIZE - SIZE * 0.5
			var m := mi.get_pixel(x, y).r
			var h := base[y * HN + x]
			var a := wx * AX.x + wz * AX.y
			var c := -wx * AX.y + wz * AX.x
			var d := absf(c - river_c(a))
			var valley := smoothstep(200.0, 3800.0, d)
			h = lerpf(105.0 + 50.0 * m, h, valley * valley)
			# the river: a shallow bed with gently sloping banks
			var rw := 150.0 + 80.0 * sin(a / 1700.0)
			if d < rw * 1.6:
				h = lerpf(44.0, h, smoothstep(rw * 0.45, rw * 1.6, d))
			if coast_x > -SIZE:
				h = _coast(wx, wz, h, base[y * HN + x], m)
			out[y * HN + x] = h
	return out


## The sea west of coast_x: the mountains run down into it in headlands
## and inlets (the coastline wanders by the broad noise), cliffs where a
## ridge meets the water, a shelf that drops into deep water, a few rocky
## islets offshore.
func _coast(wx: float, wz: float, h: float, hb: float, m: float) -> float:
	var cx := coast_x + 1300.0 * (m - 0.5) * 2.0 + 500.0 * sin(wz / 1900.0) + 350.0 * sin(wz / 640.0 + 2.0)
	var t := (wx - cx) / 900.0 # < 0 at sea
	if t >= 1.0:
		return h
	var land := smoothstep(-0.15, 1.0, t)
	var sea := lerpf(-420.0, 20.0, smoothstep(-2.5, 0.0, t))
	var out := lerpf(sea, h, land)
	if t < 0.0:
		# islets: the highest ridge tops survive offshore
		var isle := (hb / (4400.0 * (0.22 + 0.78 * m * m)) - 0.6) * 2400.0 * smoothstep(-4.0, -0.6, t)
		out = maxf(out, minf(isle, 260.0 * m + 40.0))
	return out


## Ground height under a world point (bilinear, like the GPU).
func height(x: float, z: float) -> float:
	if hmap.is_empty():
		return 0.0
	var u := (x / SIZE + 0.5) * HN - 0.5
	var v := (z / SIZE + 0.5) * HN - 0.5
	var x0 := clampi(int(floor(u)), 0, HN - 2)
	var y0 := clampi(int(floor(v)), 0, HN - 2)
	var fx := clampf(u - x0, 0.0, 1.0)
	var fy := clampf(v - y0, 0.0, 1.0)
	var a := hmap[y0 * HN + x0]
	var b := hmap[y0 * HN + x0 + 1]
	var c := hmap[(y0 + 1) * HN + x0]
	var d := hmap[(y0 + 1) * HN + x0 + 1]
	return maxf(lerpf(lerpf(a, b, fx), lerpf(c, d, fx), fy), WATER_Y)


## Is this point open water (sea or river)?
func is_water(x: float, z: float) -> bool:
	return height_raw(x, z) < WATER_Y


## Height without the water clamp (the sea floor under the sea).
func height_raw(x: float, z: float) -> float:
	if hmap.is_empty():
		return 0.0
	var u := clampi(int((x / SIZE + 0.5) * HN), 0, HN - 1)
	var v := clampi(int((z / SIZE + 0.5) * HN), 0, HN - 1)
	return hmap[v * HN + u]


# ------------------------------------------------------------ clouds

func _build_clouds() -> void:
	if clouds != null:
		clouds.queue_free()
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed * 7 + 3
	var specs: Array = []
	for c in 110:
		var a := rng.randf() * TAU
		var dist := sqrt(rng.randf()) * 16000.0
		var cx := cos(a) * dist
		var cz := sin(a) * dist
		var base := rng.randf_range(1500.0, 3800.0)
		var w := rng.randf_range(260.0, 720.0)
		var hgt := w * rng.randf_range(0.45, 0.8)
		var n := int(w / 14.0)
		for i in n:
			# a dome: bigger puffs low and in the middle, a flat base
			var u := Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1))
			if u.length() > 1.0:
				u = u.normalized() * rng.randf()
			var top := hgt * sqrt(maxf(1.0 - u.length_squared(), 0.0))
			var y := base + rng.randf() * top * 0.85
			var r := lerpf(w * 0.32, w * 0.12, u.length()) * rng.randf_range(0.7, 1.15)
			specs.append([Vector3(cx + u.x * w, y + r * 0.35, cz + u.y * w * 0.7), r, base, hgt, rng.randf()])
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = QuadMesh.new()
	mm.instance_count = specs.size()
	for i in specs.size():
		var sp: Array = specs[i]
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, sp[0]))
		mm.set_instance_custom_data(i, Color(sp[1], sp[2], sp[4], sp[3]))
	clouds = MultiMeshInstance3D.new()
	clouds.name = "PuffClouds"
	clouds.multimesh = mm
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/cloud_puff.gdshader")
	clouds.material_override = m
	clouds.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	clouds.custom_aabb = AABB(Vector3(-1e6, -1e5, -1e6), Vector3(2e6, 2e5, 2e6))
	add_child(clouds)
