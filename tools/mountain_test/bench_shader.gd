extends SceneTree
## Frame time of mountain_01's shader with the mountain filling the screen
## (the previous version against the light one). A software renderer here:
## only the ratio means anything.
## xvfb-run godot --path . --rendering-method mobile --resolution 1280x720 --script res://tools/mountain_test/bench_shader.gd -- <shader path>
const N := 40
var mi: MeshInstance3D
var frames := 0
var t0 := 0

func _initialize() -> void:
	var path: String = OS.get_cmdline_user_args()[0]
	var mesh: ArrayMesh = load("res://assets/mountain_01/mountain_01_lod0.res")
	var cam := Camera3D.new()
	cam.position = Vector3(0, 1.0, 3.2)
	cam.look_at_from_position(cam.position, Vector3(0, 0.9, 0))
	root.add_child(cam)
	mi = MeshInstance3D.new()
	mi.mesh = mesh
	var m := ShaderMaterial.new()
	m.shader = load(path)
	for t in ["tex_main", "tex_side"]:
		m.set_shader_parameter(t, MountainWorld.ground_texture("res://assets/mountain_01/tex_front.jpg"))
	for t in ["tex_rock", "tex_snow", "tex_grass", "tex_detail"]:
		m.set_shader_parameter(t, MountainWorld.ground_texture("res://assets/mountain_01/mat_rock.jpg"))
	for s in mesh.get_surface_count():
		mi.set_surface_override_material(s, m)
	root.add_child(mi)


func _process(_d: float) -> bool:
	frames += 1
	if frames == 10:
		RenderingServer.force_draw(false)
		t0 = Time.get_ticks_usec()
	if frames == 10 + N:
		print("BENCH %s: %.1f ms a frame" % [OS.get_cmdline_user_args()[0], (Time.get_ticks_usec() - t0) / 1000.0 / N])
		quit()
	return false
