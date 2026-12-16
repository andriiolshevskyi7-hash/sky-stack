extends Node
## godot --headless res://tests/forest_bench.tscn
## Counts the forest handed to the renderer (in range, not behind a mountain), before camera frustum culling.
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if DisplayServer.get_name() != "headless":
		RenderingServer.render_loop_enabled = false
	await get_tree().process_frame
	var game: Node = load("res://main.tscn").instantiate()
	add_child(game)
	await get_tree().process_frame
	var saved: int = Save.settings.get("quality", 2)
	game.start_free_cam()
	game.free_cam.ui_hidden = true
	var forest: FirForest = game.mountains.forest
	for q in [2, 0, 1]:
		Save.settings["quality"] = q
		game.apply_settings("quality")
		for point in [Vector2(34,58), Vector2(62,21)]:
			game.free_cam.teleport(point)
			if not await _sample(forest, point, q):
				get_tree().quit(1)
				return
	# Shrink the range while stationary, including previously visible cached tiles.
	Save.settings["quality"] = 0
	game.apply_settings("quality")
	if not await _sample(forest, Vector2(62,21), 0):
		get_tree().quit(1)
		return
	Save.settings["quality"] = saved
	get_tree().quit()


func _sample(forest: FirForest, point: Vector2, quality: int) -> bool:
	var idle := 0
	var deadline := Time.get_ticks_msec() + 45000
	while Time.get_ticks_msec() < deadline:
		OS.delay_msec(3)
		await get_tree().process_frame
		idle = idle + 1 if forest._jobs.is_empty() else 0
		if idle >= 12:
			break
	if idle < 12:
		push_error("Forest streaming timed out")
		return false
	var tris := 0
	var trees := 0
	for child in forest.get_children():
		if child is MultiMeshInstance3D and child.visible:
			var mm: MultiMesh = child.multimesh
			trees += mm.instance_count
			tris += mm.instance_count * mm.mesh.get_faces().size() / 3
	print("FOREST ", point, " q=", quality, " tiles=", forest.tiles.size(),
		" nodes=", forest.get_child_count(), " trees=", trees, " tris=", tris,
		" static_MiB=", snappedf(OS.get_static_memory_usage()/1048576.0, 0.1))

	if trees <= 0 or trees != forest.drawn() or forest.get_child_count() >= forest.tiles.size():
		push_error("Unexpected forest visibility or empty tile allocation")
		return false
	if DisplayServer.get_name() != "headless":
		RenderingServer.force_draw()
		RenderingServer.force_draw()
		var path := "user://forest_%d_q%d.png" % [point.x, quality]
		var image := get_viewport().get_texture().get_image()
		if image.save_png(path) != OK:
			return false
		print(ProjectSettings.globalize_path(path))
	return true
