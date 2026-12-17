extends SceneTree
## One run over the saved Valdmark maps (no fifteen-minute bake): applies
## tools/soften_ridges.gd to valdmark_height.res and valdmark_detail.res.
## The bake does the same on its own now, so run this once only, on maps
## baked before it:
##   godot --headless --path . --script res://tools/soften_valdmark_now.gd


func _init() -> void:
	var hn := MountainWorld.VALDMARK_HN
	var img: Image = load(MountainWorld.VALDMARK_HEIGHT)
	img.convert(Image.FORMAT_RF)
	var hmap := img.get_data().to_float32_array()
	var dimg: Image = load(MountainWorld.VALDMARK_DETAIL)
	var det := dimg.get_data()
	var t := Time.get_ticks_msec()
	preload("res://tools/soften_ridges.gd").apply(hmap, hn, MountainWorld.VALDMARK_SIZE, det, MountainWorld.DETAIL_N, MountainWorld.DETAIL_SIZE)
	print("soften: %d s" % ((Time.get_ticks_msec() - t) / 1000))
	var out := Image.create_from_data(hn, hn, false, Image.FORMAT_RF, hmap.to_byte_array())
	out.convert(Image.FORMAT_RH)
	var e1 := ResourceSaver.save(out, MountainWorld.VALDMARK_HEIGHT, ResourceSaver.FLAG_COMPRESS)
	var e2 := ResourceSaver.save(Image.create_from_data(dimg.get_width(), dimg.get_height(), false, Image.FORMAT_R8, det), MountainWorld.VALDMARK_DETAIL, ResourceSaver.FLAG_COMPRESS)
	print("soften: saved %d %d" % [e1, e2])
	quit(0 if e1 == OK and e2 == OK else 1)
