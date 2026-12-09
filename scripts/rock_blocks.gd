class_name RockBlocks
extends Node3D
## The broken rock of the Valdmark mountains, close up (PROMPT_MOUNTAINS,
## variant 2): angular blocks of stone standing out of the steep ground of
## the detail patch, over the heightmap's own blocks and ledges, so the
## cliffs get real overhangs, undercuts and jumbled edges the heightmap
## cannot hold. One prism mesh (six sides, a break half way up, a tilted
## top) shaped anew for every block in the vertex shader from its seed
## (shaders/rock_block.gdshader), so all blocks differ and a tile is one
## draw call. Placed the same way every time (hashes of the ground
## position), partly sunk into the slope; only below the high peaks.
## Tiles of TILE metres, shown within NEAR (beyond it a block is a pixel or
## two and the ground's own texture stands for it).

const TILE := 1024.0
const SPACING := 40.0 # metres between block spots (jittered grid)
const KEEP := 0.55
const NEAR := 3000.0
const TOP_H := 1700.0 # no blocks above (the peaks keep their clean faces)
const SIDES := 6

var mw: MountainWorld
var area := Rect2()
var tiles := [] # [{"mi": MultiMeshInstance3D, "rect": Rect2, "y": float, "n": int}]
var mesh: ArrayMesh
var mat: ShaderMaterial
var total := 0
var shown_n := 0


func setup(p_mw: MountainWorld, p_area: Rect2) -> void:
	mw = p_mw
	for t: Dictionary in tiles:
		t["mi"].queue_free()
	tiles.clear()
	total = 0
	area = p_area
	if area.size == Vector2.ZERO:
		return
	if mesh == null:
		mesh = make_block_mesh()
		mat = ShaderMaterial.new()
		mat.shader = preload("res://shaders/rock_block.gdshader")
		mat.set_shader_parameter("tex_cliff", MountainWorld.pixel_texture(MountainWorld.TEXTURES["tex_cliff"]))
		mat.set_shader_parameter("tex_snow", MountainWorld.pixel_texture(MountainWorld.TEXTURES["tex_snow"]))
	var pr := MountainWorld.patch_rect()
	mat.set_shader_parameter("has_patch", true)
	mat.set_shader_parameter("patch_tex", mw.patch_tex)
	mat.set_shader_parameter("patch_rect", Vector4(pr.position.x, pr.position.y, MountainWorld.PATCH_SIZE, float(MountainWorld.PATCH_N)))
	mat.set_shader_parameter("valley_mist", mw.valley_mist)
	var t0 := Time.get_ticks_msec()
	var k0 := Vector2i(floori(area.position.x / TILE), floori(area.position.y / TILE))
	var k1 := Vector2i(floori(area.end.x / TILE), floori(area.end.y / TILE))
	for kz in range(k0.y, k1.y + 1):
		for kx in range(k0.x, k1.x + 1):
			_make_tile(Vector2i(kx, kz))
	print("RockBlocks: %d blocks in %d tiles, %d ms" % [total, tiles.size(), Time.get_ticks_msec() - t0])


static func _h(x: int, z: int, s: int) -> float:
	var n := (x * 73856093) ^ (z * 19349663) ^ (s * 83492791)
	n = (n ^ (n >> 13)) * 1274126177
	n = n ^ (n >> 16)
	return float(n & 0xffffff) / 16777216.0


func _make_tile(key: Vector2i) -> void:
	var o := Vector2(key) * TILE
	var g0 := Vector2i(floori(o.x / SPACING), floori(o.y / SPACING))
	var g1 := Vector2i(floori((o.x + TILE) / SPACING), floori((o.y + TILE) / SPACING))
	var buf := PackedFloat32Array()
	var count := 0
	var ysum := 0.0
	for gz in range(g0.y, g1.y):
		for gx in range(g0.x, g1.x):
			if _h(gx, gz, 13) > KEEP:
				continue
			var x := (gx + 0.1 + 0.8 * _h(gx, gz, 11)) * SPACING
			var z := (gz + 0.1 + 0.8 * _h(gx, gz, 12)) * SPACING
			if not area.has_point(Vector2(x, z)):
				continue
			var y := mw.height(x, z)
			if y > TOP_H - 120.0 * _h(gx, gz, 14):
				continue
			# only on the steep rock
			var sx := (mw.height(x + 10.0, z) - mw.height(x - 10.0, z)) / 20.0
			var sz := (mw.height(x, z + 10.0) - mw.height(x, z - 10.0)) / 20.0
			var sl := sqrt(sx * sx + sz * sz)
			if sl < 1.0 or sl > 8.0:
				continue
			var w := 14.0 + 24.0 * pow(_h(gx, gz, 15), 1.5)
			var hgt := w * (0.6 + 0.6 * _h(gx, gz, 16))
			var yaw := _h(gx, gz, 17) * TAU
			var tilt_ax := Vector3(cos(yaw * 1.7), 0.0, sin(yaw * 1.7))
			var b := Basis(tilt_ax, (_h(gx, gz, 18) - 0.5) * 0.3) * Basis(Vector3.UP, yaw)
			b = b.scaled_local(Vector3(w, hgt, w * (0.7 + 0.5 * _h(gx, gz, 19))))
			# sunk into the slope: the uphill side buried, the downhill one
			# standing out
			var py := y - hgt * (0.3 + 0.3 * _h(gx, gz, 20))
			buf.append_array([b.x.x, b.y.x, b.z.x, x, b.x.y, b.y.y, b.z.y, py, b.x.z, b.y.z, b.z.z, z,
				_h(gx, gz, 21) * 97.0, _h(gx, gz, 22), 0.0, 0.0])
			count += 1
			ysum += y
	if count == 0:
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = count
	mm.buffer = buf
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	add_child(mi)
	tiles.append({"mi": mi, "rect": Rect2(o, Vector2.ONE * TILE), "y": ysum / count, "n": count})
	total += count


func _process(_delta: float) -> void:
	shown_n = 0
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var cp := cam.global_position
	for t: Dictionary in tiles:
		var r: Rect2 = t["rect"]
		var q := Vector2(clampf(cp.x, r.position.x, r.end.x), clampf(cp.z, r.position.y, r.end.y))
		var d := Vector3(q.x - cp.x, float(t["y"]) - cp.y, q.y - cp.z).length()
		t["mi"].visible = d < NEAR
		if d < NEAR:
			shown_n += int(t["n"])


## The block: a six-sided prism from y -0.4 (buried) to 1 (its top), a
## ring half way up where its faces break, a bevel ring under the top
## (chamfered edges), a cap. 42 triangles. COLOR.r: the corner (0..5)/8,
## COLOR.g: the ring (0 base, 0.5 middle, 0.75 bevel, 1 top), COLOR.b: 1 on
## the cap's centre. The shader moves every corner by the block's seed.
static func make_block_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := [[-0.4, 0.0], [0.45, 0.5], [0.85, 0.75], [1.0, 1.0]]
	var pt := func(k: int, ri: int) -> Array:
		var a := TAU * float(k % SIDES) / SIDES
		var y: float = rings[ri][0]
		return [Vector3(cos(a) * 0.5, y, sin(a) * 0.5), Color(float(k % SIDES) / 8.0, rings[ri][1], 0.0)]
	for k in SIDES:
		for ri in 3:
			var q := [pt.call(k, ri), pt.call(k + 1, ri), pt.call(k + 1, ri + 1), pt.call(k, ri + 1)]
			for idx: int in [0, 2, 1, 0, 3, 2]:
				st.set_color(q[idx][1])
				st.add_vertex(q[idx][0])
	# the cap
	for k in SIDES:
		var c := [Vector3(0.0, 1.0, 0.0), Color(0.0, 1.0, 1.0)]
		for v: Array in [c, pt.call(k + 1, 3), pt.call(k, 3)]:
			st.set_color(v[1])
			st.add_vertex(v[0])
	st.generate_normals()
	return st.commit()
