extends "res://proto/mountain_test/mountain_2a.gd"
## Mountain casting on exact data: swissALTI3D 2 m ((c) swisstopo) for the
## mountain, Copernicus GLO-30 for the mountains around it, prepared once by
## tools/mountain_test/prepare_swiss.py. Only the real shape, grey; the
## light and haze of stage 2A, sun from the side.

const FAR_RES := 256  # far mesh vertices per side over 40 km (~156 m)

var near_mi: MeshInstance3D


func _ready() -> void:
	cam_dmin = 3000.0
	cam_dmax = 8000.0
	_build_env()  # (a stage script may change the camera range here)
	sun.shadow_normal_bias = 2.0
	sun.directional_shadow_max_distance = 40000.0
	load_mountain(mountain)
	frame_view(bearing_deg)


func load_mountain(key: String) -> void:
	mountain = key
	var base := "res://assets/mountain_test/" + key
	meta = JSON.parse_string(FileAccess.get_file_as_string(base + ".json"))
	grid = int(meta["grid"])
	size_m = float(meta["size_m"])
	height_m = float(meta["height_m"])
	var raw := FileAccess.get_file_as_bytes(base + "_far.r16")
	heights.resize(grid * grid)
	for i in grid * grid:
		heights[i] = raw.decode_u16(i * 2) / 65535.0
	var himg := Image.create_from_data(grid, grid, false, Image.FORMAT_RF, heights.to_byte_array())
	# far
	var fm := ShaderMaterial.new()
	fm.shader = load("res://proto/mountain_test/mountain_swiss_far.gdshader")
	fm.set_shader_parameter("hmap", ImageTexture.create_from_image(himg))
	fm.set_shader_parameter("nao", _bake(base + "_far_nao.png"))
	fm.set_shader_parameter("height_m", height_m)
	fm.set_shader_parameter("size_m", size_m)
	fm.set_shader_parameter("near_size_m", float(meta["near_size_m"]))
	var pm := PlaneMesh.new()
	pm.size = Vector2(size_m, size_m)
	pm.subdivide_width = FAR_RES - 2
	pm.subdivide_depth = FAR_RES - 2
	if terrain == null:
		terrain = MeshInstance3D.new()
		add_child(terrain)
	terrain.mesh = pm
	terrain.material_override = fm
	terrain.custom_aabb = AABB(Vector3(-size_m / 2, -100, -size_m / 2), Vector3(size_m, height_m + 100, size_m))
	# near
	var nmat := ShaderMaterial.new()
	nmat.shader = load("res://proto/mountain_test/mountain_swiss_near.gdshader")
	nmat.set_shader_parameter("nao", _bake(base + "_near_nao.png"))
	nmat.set_shader_parameter("near_size_m", float(meta["near_size_m"]))
	if near_mi == null:
		near_mi = MeshInstance3D.new()
		add_child(near_mi)
	near_mi.mesh = _near_mesh(base + "_near.mesh", int(meta["near_vertices"]), int(meta["near_triangles"]))
	near_mi.material_override = nmat
	summit = Vector3(0, height_at(0, 0), 0)


func _near_mesh(path: String, nv: int, nt: int) -> ArrayMesh:
	var raw := FileAccess.get_file_as_bytes(path)
	var pos := raw.slice(0, nv * 12).to_float32_array()
	var nrm := raw.slice(nv * 12, nv * 24).to_float32_array()
	var idx := raw.slice(nv * 24, nv * 24 + nt * 12).to_int32_array()
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	v.resize(nv)
	n.resize(nv)
	for i in nv:
		v[i] = Vector3(pos[i * 3], pos[i * 3 + 1], pos[i * 3 + 2])
		n[i] = Vector3(nrm[i * 3], nrm[i * 3 + 1], nrm[i * 3 + 2])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return am


func set_colored(_on: bool) -> void:
	pass
