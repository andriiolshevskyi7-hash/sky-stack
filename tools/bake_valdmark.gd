extends SceneTree
## Bakes the Valdmark campaign map (MAP_SPEC.md): runs tools/gen_valdmark.py
## (numpy + gcc for the erosion) and saves its output as Godot resources:
##   assets/terrain/valdmark_height.res  heights, half floats (RH)
##   assets/terrain/valdmark_feat.res    river / open water / sea fog (RGBA8)
##   assets/terrain/valdmark_trees.res   fir density (L8)
## Run after changing the generator:
##   godot --headless --script res://tools/bake_valdmark.gd
## Only the fir density, from the heights of the last bake:
##   godot --headless --script res://tools/bake_valdmark.gd -- --trees-only


func _init() -> void:
	var dir := ProjectSettings.globalize_path("user://bake/valdmark")
	DirAccess.make_dir_recursive_absolute(dir)
	var gen := ProjectSettings.globalize_path("res://tools/gen_valdmark.py")
	var out: Array = []
	var trees_only := "--trees-only" in OS.get_cmdline_user_args()
	print("bake: gen_valdmark.py (about two minutes)")
	if OS.execute("python3", [gen, dir] + (["--trees-only"] if trees_only else []), out, true) != 0:
		push_error("gen_valdmark.py failed: %s" % str(out))
		quit(1)
		return
	var hn := MountainWorld.VALDMARK_HN
	var fn := MountainWorld.VALDMARK_FN
	var tb := FileAccess.get_file_as_bytes(dir + "/trees.u8")
	if tb.size() != fn * fn:
		push_error("bake: wrong trees size %d" % tb.size())
		quit(1)
		return
	var trees := Image.create_from_data(fn, fn, false, Image.FORMAT_L8, tb)
	var e3 := ResourceSaver.save(trees, MountainWorld.VALDMARK_TREES, ResourceSaver.FLAG_COMPRESS)
	if trees_only:
		print("bake: trees saved (%d)" % e3)
		quit(0 if e3 == OK else 1)
		return
	var hb := FileAccess.get_file_as_bytes(dir + "/height.f32")
	var fb := FileAccess.get_file_as_bytes(dir + "/feat.u8")
	if hb.size() != hn * hn * 4 or fb.size() != fn * fn * 4:
		push_error("bake: wrong sizes %d %d" % [hb.size(), fb.size()])
		quit(1)
		return
	var img := Image.create_from_data(hn, hn, false, Image.FORMAT_RF, hb)
	img.convert(Image.FORMAT_RH)
	var e1 := ResourceSaver.save(img, MountainWorld.VALDMARK_HEIGHT, ResourceSaver.FLAG_COMPRESS)
	var feat := Image.create_from_data(fn, fn, false, Image.FORMAT_RGBA8, fb)
	var e2 := ResourceSaver.save(feat, MountainWorld.VALDMARK_FEAT, ResourceSaver.FLAG_COMPRESS)
	print("bake: saved (%d, %d, %d)" % [e1, e2, e3])
	quit(0 if e1 == OK and e2 == OK and e3 == OK else 1)
