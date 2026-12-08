extends SceneTree
## Bakes the Valdmark campaign map (MAP_SPEC.md): runs tools/gen_valdmark.py
## (numpy + gcc for the erosion) and saves its output as Godot resources:
##   assets/terrain/valdmark_height.res  heights, half floats (RH)
##   assets/terrain/valdmark_feat.res    river / open water / sea fog (RGBA8)
## Run after changing the generator:
##   godot --headless --script res://tools/bake_valdmark.gd


func _init() -> void:
	var dir := ProjectSettings.globalize_path("user://bake/valdmark")
	DirAccess.make_dir_recursive_absolute(dir)
	var gen := ProjectSettings.globalize_path("res://tools/gen_valdmark.py")
	var out: Array = []
	print("bake: gen_valdmark.py (about two minutes)")
	if OS.execute("python3", [gen, dir], out, true) != 0:
		push_error("gen_valdmark.py failed: %s" % str(out))
		quit(1)
		return
	var hn := MountainWorld.VALDMARK_HN
	var fn := MountainWorld.VALDMARK_FN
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
	print("bake: saved (%d, %d)" % [e1, e2])
	quit(0 if e1 == OK and e2 == OK else 1)
