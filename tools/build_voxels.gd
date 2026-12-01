extends SceneTree
## Prebuilds the voxel fighters (VoxelPlane) into assets/planes:
## voxel_<kind>.res (fine, 3.5 cm voxels, the planes near the camera) and
## voxel_<kind>_lo.res (coarse, 7 cm, the far ones), so the game loads them
## instantly instead of voxelising on the phone.
## Run after changing voxel_plane.gd: godot --headless --script res://tools/build_voxels.gd


func _init() -> void:
	DirAccess.make_dir_recursive_absolute("res://assets/planes")
	for k: String in VoxelPlane.KINDS:
		for lo in [false, true]:
			var t0 := Time.get_ticks_msec()
			var pack := VoxelPlane.build_pack(k, VoxelPlane.V_LO if lo else VoxelPlane.V)
			var tris := 0
			for i in pack.get_surface_count():
				tris += pack.surface_get_array_len(i) / 3
			var path := "res://assets/planes/voxel_%s%s.res" % [k, "_lo" if lo else ""]
			var err := ResourceSaver.save(pack, path, ResourceSaver.FLAG_COMPRESS)
			print("%s: %d triangles, %d ms, save %d" % [path, tris, Time.get_ticks_msec() - t0, err])
	quit()
