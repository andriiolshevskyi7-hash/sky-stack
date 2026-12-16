extends SceneTree
## Renders the mountain casting: every mountain from 8 bearings (every 45
## degrees) to OUTDIR/<key>_<bearing>.png. Needs a window (xvfb):
## godot --path . --script res://tools/mountain_test/render_cast.gd -- OUTDIR [key ...]

const BEARINGS := [0, 45, 90, 135, 180, 225, 270, 315]
var out := "/tmp"
var keys := ["monviso", "robson", "weisshorn"]
var scene: Node3D
var jobs := []
var frame := 0


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		out = a[0]
	if a.size() > 1:
		keys = a.slice(1)
	for k in keys:
		for b in BEARINGS:
			jobs.append([k, b])
	scene = load("res://proto/mountain_test/mountain_cast.tscn").instantiate()
	scene.mountain = keys[0]
	root.add_child(scene)


func _process(_d: float) -> bool:
	if jobs.is_empty():
		return true
	var j: Array = jobs[0]
	if frame == 0:
		if scene.mountain != j[0] or scene.terrain == null:
			scene.load_mountain(j[0])
		scene.frame_view(float(j[1]))
	frame += 1
	if frame == 4:
		var img := root.get_texture().get_image()
		img.save_png("%s/%s_%03d.png" % [out, j[0], j[1]])
		print("saved ", j, " fov ", snappedf(scene.cam.fov, 0.1), " eye ", scene.cam.position.round())
		jobs.pop_front()
		frame = 0
	return false
