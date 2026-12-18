extends Node
## Shared textures and materials the world draws with, built once at start
## (autoload "Gfx"): the cloud coverage and detail noise, the 3D noise of the
## clouds, contrails and vapour, the water's normal map, the player's plane
## shadow on the ground, the effects' material.

var cloud_img: Image
var cloud_tex: ImageTexture
var cloud_detail_img: Image
var cloud_detail_tex: ImageTexture
var cloud_noise3d: ImageTexture3D
var cloud_cov_img: Image
var cloud_cov_tex: ImageTexture
var water_nrm_tex: ImageTexture
var plane_shadow_tex: ImageTexture
## The shadow texture's size in game units (a texel a unit).
const SHADOW_SIZE := 64
## the shadow texture's side in game units (64 texels, 4.3 a plane metre)
const SHADOW_WORLD := SHADOW_SIZE * PlaneModel.SCALE / (40.0 / 9.3)
var fx_mat: ShaderMaterial


func _ready() -> void:
	var t0 := Time.get_ticks_msec()
	var noise := FastNoiseLite.new()
	noise.seed = 9
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.035
	noise.fractal_octaves = 3
	cloud_img = noise.get_seamless_image(128, 128)
	cloud_tex = ImageTexture.create_from_image(cloud_img)
	# billowy erosion detail for the volumetric clouds (inverted cellular)
	var cell := FastNoiseLite.new()
	cell.seed = 31
	cell.noise_type = FastNoiseLite.TYPE_CELLULAR
	cell.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
	cell.frequency = 0.06
	cell.fractal_type = FastNoiseLite.FRACTAL_FBM
	cell.fractal_octaves = 2
	cloud_detail_img = cell.get_seamless_image(128, 128)
	cloud_detail_tex = ImageTexture.create_from_image(cloud_detail_img)
	cloud_noise3d = _noise3d_cached(32)
	var cn := FastNoiseLite.new()
	cn.seed = 9
	cn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	cn.frequency = 0.03
	cn.fractal_octaves = 2
	cn.fractal_gain = 0.3
	cloud_cov_img = cn.get_seamless_image(128, 128)
	cloud_cov_tex = ImageTexture.create_from_image(cloud_cov_img)
	plane_shadow_tex = _plane_shadow()
	RenderingServer.global_shader_parameter_set("jet_shadow_tex", plane_shadow_tex)
	RenderingServer.global_shader_parameter_set("jet_shadow_size", SHADOW_WORLD)
	RenderingServer.global_shader_parameter_set("cloud_tex", cloud_tex)
	RenderingServer.global_shader_parameter_set("cloud_cov_tex", cloud_cov_tex)
	water_nrm_tex = _make_water_nrm(128)
	RenderingServer.global_shader_parameter_set("water_nrm", water_nrm_tex)
	fx_mat = ShaderMaterial.new()
	fx_mat.shader = preload("res://shaders/fx.gdshader")
	print("Gfx: built in %d ms" % (Time.get_ticks_msec() - t0))


## The touring plane seen from above (PlaneModel, 4.3 texels a plane metre, the
## nose up / towards -z): its fuselage, wings and tailplane as one
## silhouette for the sun shadow on the ground.
func _plane_shadow() -> ImageTexture:
	var n := SHADOW_SIZE
	var img := Image.create_empty(n, n, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var k := 40.0 / 9.3 # texels a plane metre
	for y in n:
		for x in n:
			# texel centre in the plane's own metres
			var px := (x + 0.5 - n * 0.5) / k
			var pz := (y + 0.5 - n * 0.5) / k
			var ax := absf(px)
			var on := false
			# fuselage: nose -4.65, tail 4.33, 0.62 half-wide, thinning aft
			if pz > -4.65 and pz < 4.33:
				var hw := 0.62 * (1.0 - smoothstep(0.0, 4.33, pz) * 0.9)
				on = ax < hw
			# wing: half chord 1.22 at the root, 0.5 at the tip (5.22)
			if ax < 5.22:
				var hc := lerpf(1.22, 0.5, ax / 5.22) * sqrt(maxf(0.0, 1.0 - pow(ax / 5.22, 6.0)))
				on = on or absf(pz + 1.03) < hc
			# tailplane: half span 1.79, half chord 0.68 round 3.6 aft
			if ax < 1.79:
				var tc := lerpf(0.68, 0.3, ax / 1.79)
				on = on or absf(pz - 3.6) < tc
			if on:
				img.set_pixel(x, y, Color(0, 0, 0, 1))
	return ImageTexture.create_from_image(img)


func _noise3d_cached(n: int) -> ImageTexture3D:
	var path := "user://cache/noise3d_%d_v1.raw" % n
	var bytes := PackedByteArray()
	if FileAccess.file_exists(path):
		var f := FileAccess.open(path, FileAccess.READ)
		if f != null:
			bytes = f.get_buffer(f.get_length())
	if bytes.size() == n * n * n:
		var layers: Array[Image] = []
		for z in n:
			layers.append(Image.create_from_data(n, n, false, Image.FORMAT_R8, bytes.slice(z * n * n, (z + 1) * n * n)))
		var t := ImageTexture3D.new()
		t.create(Image.FORMAT_R8, n, n, n, false, layers)
		return t
	var tex := _make_noise3d(n)
	var out := PackedByteArray()
	for img: Image in tex.get_data():
		out.append_array(img.get_data())
	DirAccess.make_dir_recursive_absolute("user://cache")
	var w := FileAccess.open(path, FileAccess.WRITE)
	if w != null:
		w.store_buffer(out)
	return tex


## Tileable 3D billow noise (n^3, R8) for the volumetric clouds' erosion:
## inverted Worley (one feature point per 8^3 cell, wrapped) mixed with a
## finer value noise. ~30 ms at start-up.
func _make_water_nrm(n: int) -> ImageTexture:
	var hn := FastNoiseLite.new()
	hn.seed = 21
	hn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	hn.frequency = 0.045
	hn.fractal_octaves = 3
	hn.fractal_gain = 0.45
	var hi := hn.get_seamless_image(n, n)
	var fn := FastNoiseLite.new()
	fn.seed = 5
	fn.noise_type = FastNoiseLite.TYPE_CELLULAR
	fn.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	fn.frequency = 0.07
	fn.fractal_octaves = 2
	var fi := fn.get_seamless_image(n, n)
	var h := PackedFloat32Array()
	h.resize(n * n)
	for y in n:
		for x in n:
			h[y * n + x] = hi.get_pixel(x, y).r
	var out := Image.create(n, n, false, Image.FORMAT_RGB8)
	for y in n:
		for x in n:
			# slopes by central differences, wrapping (the texture tiles)
			var dx := h[y * n + (x + 1) % n] - h[y * n + (x + n - 1) % n]
			var dy := h[((y + 1) % n) * n + x] - h[((y + n - 1) % n) * n + x]
			out.set_pixel(x, y, Color(clampf(0.5 + dx * 2.2, 0.0, 1.0), clampf(0.5 + dy * 2.2, 0.0, 1.0), fi.get_pixel(x, y).r))
	out.generate_mipmaps()
	return ImageTexture.create_from_image(out)


func _make_noise3d(n: int) -> ImageTexture3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5150
	var cells := 4
	var cs := float(n) / cells
	var pts := {}
	for cz in cells:
		for cy in cells:
			for cx in cells:
				pts[Vector3i(cx, cy, cz)] = (Vector3(cx, cy, cz) + Vector3(rng.randf(), rng.randf(), rng.randf())) * cs
	var vals := PackedFloat32Array()
	vals.resize(8 * 8 * 8)
	for i in vals.size():
		vals[i] = rng.randf()
	var layers: Array[Image] = []
	for z in n:
		var data := PackedByteArray()
		data.resize(n * n)
		for y in n:
			for x in n:
				var p := Vector3(x + 0.5, y + 0.5, z + 0.5)
				var c := Vector3i(int(p.x / cs), int(p.y / cs), int(p.z / cs))
				var best := 1e9
				for dz in range(-1, 2):
					for dy in range(-1, 2):
						for dx in range(-1, 2):
							var k := Vector3i(posmod(c.x + dx, cells), posmod(c.y + dy, cells), posmod(c.z + dz, cells))
							var q: Vector3 = pts[k] + Vector3(c.x + dx - k.x, c.y + dy - k.y, c.z + dz - k.z) * cs
							best = minf(best, p.distance_squared_to(q))
				var w := clampf(sqrt(best) / (cs * 0.9), 0.0, 1.0)
				# value noise on an 8^3 lattice (trilinear, wrapped)
				var g := Vector3(x, y, z) / n * 8.0
				var i0 := Vector3i(int(g.x), int(g.y), int(g.z))
				var f := g - Vector3(i0)
				var v := 0.0
				for cz2 in 2:
					for cy2 in 2:
						for cx2 in 2:
							var wgt := (f.x if cx2 else 1.0 - f.x) * (f.y if cy2 else 1.0 - f.y) * (f.z if cz2 else 1.0 - f.z)
							var ix := (i0.x + cx2) % 8
							var iy := (i0.y + cy2) % 8
							var iz := (i0.z + cz2) % 8
							v += vals[(iz * 8 + iy) * 8 + ix] * wgt
				data[y * n + x] = clampi(int((w * 0.7 + v * 0.3) * 255.0), 0, 255)
		layers.append(Image.create_from_data(n, n, false, Image.FORMAT_R8, data))
	var t := ImageTexture3D.new()
	t.create(Image.FORMAT_R8, n, n, n, false, layers)
	return t
