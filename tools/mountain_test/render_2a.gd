extends SceneTree
## Stage 2A renders: Mount Robson (eroded) from the chosen bearings, grey and
## coloured, to OUTDIR/<bearing>_<grey|color>.png. Needs a window (xvfb):
## godot --path . --script res://tools/mountain_test/render_2a.gd -- OUTDIR

const BEARINGS := [315, 0, 90]
var out := "/tmp"
var scene: Node3D
var jobs := []
var frame := 0


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		out = a[0]
	for b in BEARINGS:
		for c in [false, true]:
			jobs.append([b, c])
	scene = load("res://proto/mountain_test/mountain_2a.tscn").instantiate()
	root.add_child(scene)


func _process(_d: float) -> bool:
	if jobs.is_empty():
		return true
	var j: Array = jobs[0]
	if frame == 0:
		scene.frame_view(float(j[0]))
		scene.set_colored(j[1])
	frame += 1
	if frame == 4:
		var img := root.get_texture().get_image()
		img.save_png("%s/%03d_%s.png" % [out, j[0], "color" if j[1] else "grey"])
		print("saved ", j, " fov ", snappedf(scene.cam.fov, 0.1), " eye ", scene.cam.position.round())
		jobs.pop_front()
		frame = 0
	return false
