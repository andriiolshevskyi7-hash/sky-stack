extends SceneTree
## Bakes the Valdmark campaign map (MAP_SPEC.md): runs tools/gen_valdmark.py
## (numpy + gcc for the erosion) and saves its output as Godot resources:
##   assets/terrain/valdmark_height.res  heights, half floats (RH)
##   assets/terrain/valdmark_feat.res    river / open water / sea fog (RGBA8)
##   assets/terrain/valdmark_trees.res   fir density (L8)
##   assets/terrain/valdmark_detail.res  the 7.8 m detail over the battle area:
##                                       what the heights miss, 1 m steps (R8)
##   assets/terrain/valdmark_groves.res  fir groves, 15.6 m (L8)
## Run after changing the generator (about fifteen minutes):
##   godot --headless --script res://tools/bake_valdmark.gd
## Only the detail again, from the coarse heights of the last full run:
##   godot --headless --script res://tools/bake_valdmark.gd -- --detail-only
## Only save what the generator last wrote:  ... -- --no-gen


func _init() -> void:
	var dir := ProjectSettings.globalize_path("user://bake/valdmark")
	DirAccess.make_dir_recursive_absolute(dir)
	var gen := ProjectSettings.globalize_path("res://tools/gen_valdmark.py")
	var out: Array = []
	var flags := ["--detail-only"] if "--detail-only" in OS.get_cmdline_user_args() else []
	print("bake: gen_valdmark.py")
	if "--no-gen" not in OS.get_cmdline_user_args() and OS.execute("python3", [gen, dir] + flags, out, true) != 0:
		push_error("gen_valdmark.py failed: %s" % str(out))
		quit(1)
		return
	var hn := MountainWorld.VALDMARK_HN
	var fn := MountainWorld.VALDMARK_FN
	var dn := MountainWorld.DETAIL_N
	var db := FileAccess.get_file_as_bytes(dir + "/detail.u8")
	var gb := FileAccess.get_file_as_bytes(dir + "/groves.u8")
	var tb := FileAccess.get_file_as_bytes(dir + "/trees.u8")
	if db.size() != dn * dn or gb.size() != dn * dn / 4 or tb.size() != fn * fn:
		push_error("bake: wrong detail / groves / trees size %d %d %d" % [db.size(), gb.size(), tb.size()])
		quit(1)
		return
	var e5 := ResourceSaver.save(Image.create_from_data(dn / 2, dn / 2, false, Image.FORMAT_L8, gb), MountainWorld.VALDMARK_GROVES, ResourceSaver.FLAG_COMPRESS)
	var e3 := ResourceSaver.save(Image.create_from_data(fn, fn, false, Image.FORMAT_L8, tb), MountainWorld.VALDMARK_TREES, ResourceSaver.FLAG_COMPRESS)
	var hb := FileAccess.get_file_as_bytes(dir + "/height.f32")
	var fb := FileAccess.get_file_as_bytes(dir + "/feat.u8")
	if hb.size() != hn * hn * 4 or fb.size() != fn * fn * 4:
		push_error("bake: wrong sizes %d %d" % [hb.size(), fb.size()])
		quit(1)
		return
	var img := Image.create_from_data(hn, hn, false, Image.FORMAT_RF, hb)
	var relief := preload("res://tools/valdmark_relief.gd").new()
	var shaped := relief.shape_relief(img, db)
	relief.free()
	var e4 := ResourceSaver.save(shaped[1], MountainWorld.VALDMARK_DETAIL, ResourceSaver.FLAG_COMPRESS)
	var e1 := ResourceSaver.save(shaped[0], MountainWorld.VALDMARK_HEIGHT, ResourceSaver.FLAG_COMPRESS)
	var feat := Image.create_from_data(fn, fn, false, Image.FORMAT_RGBA8, fb)
	var e2 := ResourceSaver.save(feat, MountainWorld.VALDMARK_FEAT, ResourceSaver.FLAG_COMPRESS)
	print("bake: saved (%d, %d, %d, %d, %d)" % [e1, e2, e3, e4, e5])
	quit(0 if e1 == OK and e2 == OK and e3 == OK and e4 == OK and e5 == OK else 1)
