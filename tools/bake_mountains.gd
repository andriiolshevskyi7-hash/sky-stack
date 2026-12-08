extends SceneTree
## Bakes the mountain maps' heightmaps with droplet erosion into
## assets/terrain (one per mountain map in Maps.LIST): the mountains alone,
## the valley / coast laid over them (so rain drains into the valley and the
## sea), tools/terrain_erode.c run over that, then the valley, river and
## coast laid again exactly. Needs gcc. Run after changing the terrain:
##   godot --headless --script res://tools/bake_mountains.gd


func _init() -> void:
	var dir := ProjectSettings.globalize_path("user://bake")
	DirAccess.make_dir_recursive_absolute(dir)
	var exe := dir + "/terrain_erode"
	var src := ProjectSettings.globalize_path("res://tools/terrain_erode.c")
	var out: Array = []
	print("bake: compiling")
	if OS.execute("gcc", ["-O2", "-o", exe, src, "-lm"], out, true) != 0:
		push_error("gcc failed: %s" % str(out))
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute("res://assets/terrain")
	for def: Dictionary in Maps.LIST:
		if def.get("world", "") != "mountains" or def.has("kind"):
			continue
		var t0 := Time.get_ticks_msec()
		var mw := MountainWorld.new()
		mw._seed = int(def["seed"])
		mw.coast_x = float(def.get("coast_x", -1e9))
		print("bake: base ", mw._seed)
		var base := MountainWorld.base_heights(mw._seed)
		print("bake: shape")
		var pre := mw.shape(base)
		var fin := dir + "/in.f32"
		var fout := dir + "/out.f32"
		var f := FileAccess.open(fin, FileAccess.WRITE)
		f.store_buffer(pre.to_byte_array())
		f.close()
		print("bake: erode")
		var drops := str(int(MountainWorld.HN * MountainWorld.HN * 0.6))
		if OS.execute(exe, [fin, fout, str(MountainWorld.HN), str(MountainWorld.SIZE / MountainWorld.HN), drops, str(mw._seed)], out, true) != 0:
			push_error("erosion failed: %s" % str(out))
			quit(1)
			return
		var eroded := FileAccess.get_file_as_bytes(fout).to_float32_array()
		var hm := mw.shape(eroded)
		var img := Image.create_from_data(MountainWorld.HN, MountainWorld.HN, false, Image.FORMAT_RF, hm.to_byte_array())
		var path := MountainWorld.asset_path(mw.bake_key())
		var err := ResourceSaver.save(img, path, ResourceSaver.FLAG_COMPRESS)
		print("%s: %d ms, save %d" % [path, Time.get_ticks_msec() - t0, err])
		mw.free()
	quit()
