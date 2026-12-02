extends SceneTree
## Prebuilds the voxel fighters (VoxelPlane) into assets/planes and the
## ground units (VoxelUnit) into assets/units (unit_<kind>[_lo].res):
## voxel_<kind>.res (fine, the planes near the camera) and voxel_<kind>_lo.res
## (coarse, 2x voxels, the far ones), so the game loads them
## instantly instead of voxelising on the phone.
## Run after changing voxel_plane.gd: godot --headless --script res://tools/build_voxels.gd


func _init() -> void:
	var only := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute("res://assets/planes")
	for k: String in VoxelPlane.KINDS:
		if not only.is_empty() and not only.has(k):
			continue
		for lo in [false, true]:
			var t0 := Time.get_ticks_msec()
			var pack := VoxelPlane.build_pack(k, lo)
			var tris := 0
			for i in pack.get_surface_count():
				tris += pack.surface_get_array_len(i) / 3
			var path := "res://assets/planes/voxel_%s%s.res" % [k, "_lo" if lo else ""]
			var err := ResourceSaver.save(pack, path, ResourceSaver.FLAG_COMPRESS)
			print("%s: %d triangles, %d ms, save %d" % [path, tris, Time.get_ticks_msec() - t0, err])
	DirAccess.make_dir_recursive_absolute("res://assets/units")
	for k: String in VoxelUnit.KINDS:
		if not only.is_empty() and not only.has(k) and not only.has("units"):
			continue
		for lo in [false, true]:
			var t0 := Time.get_ticks_msec()
			var pack := VoxelUnit.build_pack(k, lo)
			var tris := 0
			for i in pack.get_surface_count():
				tris += pack.surface_get_array_len(i) / 3
			var path := VoxelUnit._path(k, lo)
			var err := ResourceSaver.save(pack, path, ResourceSaver.FLAG_COMPRESS)
			print("%s: %d triangles, %d ms, save %d" % [path, tris, Time.get_ticks_msec() - t0, err])
	quit()
