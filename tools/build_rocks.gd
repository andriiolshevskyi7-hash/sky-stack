extends SceneTree
## Prebuilds the rock kit (RockKit, rock_kit_01.png) into assets/rocks:
## rock_<kind>_l<lod>.res, three levels of detail each.
## Run after changing rock_kit.gd: godot --headless --script res://tools/build_rocks.gd


func _init() -> void:
	DirAccess.make_dir_recursive_absolute("res://assets/rocks")
	for k: String in RockKit.KINDS:
		for l in RockKit.LODS:
			var m := RockKit.build(k, l)
			var p := RockKit.path(k, l)
			var err := ResourceSaver.save(m, p, ResourceSaver.FLAG_COMPRESS)
			print("%s: %d triangles, save %d" % [p, m.surface_get_array_len(0) / 3, err])
	quit()
