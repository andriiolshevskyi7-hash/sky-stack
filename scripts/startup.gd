extends Control

const GAME := "res://main.tscn"
var progress := []
var failed := false

func _ready() -> void:
	if OS.is_debug_build():
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--lang="):
				TranslationServer.set_locale(arg.trim_prefix("--lang="))
	failed = ResourceLoader.load_threaded_request(GAME) != OK

func _process(_delta: float) -> void:
	queue_redraw()
	if failed:
		return
	var status := ResourceLoader.load_threaded_get_status(GAME, progress)
	if status == ResourceLoader.THREAD_LOAD_LOADED:
		set_process(false)
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			if OS.is_debug_build():
				for arg in OS.get_cmdline_user_args():
					if arg.begins_with("--boot-shot="):
						get_viewport().get_texture().get_image().save_png(arg.trim_prefix("--boot-shot="))
		get_tree().change_scene_to_packed(ResourceLoader.load_threaded_get(GAME))
	elif status != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		failed = true

func _draw() -> void:
	UI.backdrop(self, preload("res://assets/backgrounds/loading/loading_1.png"),size)
	var s := minf(size.y / 720, size.x / 960)
	var pos := Vector2(60*s,size.y-84*s)
	UI.text(self,pos,tr("TITLE_NAME"),46*s)
	UI.text(self,pos+Vector2(0,35)*s,tr("BOOT_ERROR" if failed else "BOOT_LOADING"),17*s,UI.GOLD)
	var fill := float(progress[0]) if not progress.is_empty() else 0.0
	var track := Rect2(Vector2(60*s,size.y-28*s),Vector2(size.x-120*s,4*s))
	draw_rect(track,UI.BORDER_DIM)
	track.size.x *= fill
	draw_rect(track,UI.GOLD)
