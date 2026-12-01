extends SceneTree
## Prebuilds the voxel fighters (VoxelPlane) into assets/planes/voxel_<kind>.res
## so the game loads them instantly instead of voxelising on the phone.
## Run after changing voxel_plane.gd: godot --headless --script res://tools/build_voxels.gd


func _init() -> void:
	DirAccess.make_dir_recursive_absolute("res://assets/planes")
	for k: String in VoxelPlane.KINDS:
		var t0 := Time.get_ticks_msec()
		var pack := VoxelPlane.build_pack(k)
		var tris := 0
		for i in pack.get_surface_count():
			tris += pack.surface_get_array_len(i) / 3
		var err := ResourceSaver.save(pack, "res://assets/planes/voxel_%s.res" % k, ResourceSaver.FLAG_COMPRESS)
		print("%s: %d triangles, %d ms, save %d" % [k, tris, Time.get_ticks_msec() - t0, err])
	quit()
