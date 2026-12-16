extends SceneTree
## Stage 2B renders: Bietschhorn from the chosen bearings plus a close-up of
## the main one, to OUTDIR/<bearing>.png and OUTDIR/225_close.png.
## Needs a window (xvfb):
## godot --path . --script res://tools/mountain_test/render_2b.gd -- OUTDIR

const BEARINGS := [225, 180, 90, 270]
var out := "/tmp"
var scene: Node3D
var jobs := []
var frame := 0


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		out = a[0]
	for b in BEARINGS:
		jobs.append([b, false])
	jobs.append([225, true])
	scene = load("res://proto/mountain_test/mountain_2b.tscn").instantiate()
	root.add_child(scene)


func _process(_d: float) -> bool:
	if jobs.is_empty():
		return true
	var j: Array = jobs[0]
	if frame == 0:
		scene.frame_view(float(j[0]))
		if j[1]:
			# close-up: the same camera, a long lens on the upper mountain
			var cam: Camera3D = scene.cam
			var target: Vector3 = scene.summit - Vector3(0, scene.summit.y * 0.12, 0)
			cam.fov = cam.fov / 2.6
			cam.look_at(target, Vector3.UP)
	frame += 1
	if frame == 4:
		var name := "%03d%s" % [j[0], "_close" if j[1] else ""]
		root.get_texture().get_image().save_png("%s/%s.png" % [out, name])
		print("saved ", name, " fov ", snappedf(scene.cam.fov, 0.1), " eye ", scene.cam.position.round())
		jobs.pop_front()
		frame = 0
	return false
