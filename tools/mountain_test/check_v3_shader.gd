extends SceneTree
## Compiles the pack's own mountain_v3.gdshader (and the game's version) on
## the LOD0 mesh in a rendered frame; errors show as SHADER ERROR in the log.
## xvfb-run godot --path . --script res://tools/mountain_test/check_v3_shader.gd
var frames := 0

func _initialize() -> void:
	var mesh: ArrayMesh = load("res://assets/mountain_01/mountain_01_lod0.res")
	var cam := Camera3D.new()
	cam.position = Vector3(0, 1.5, 7)
	root.add_child(cam)
	var x := -4.0
	for path in ["res://assets/mountain_01/mountain_v3.gdshader", "res://shaders/mountain_01.gdshader"]:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.position.x = x
		x += 8.0
		var m := ShaderMaterial.new()
		m.shader = load(path)
		for s in mesh.get_surface_count():
			mi.set_surface_override_material(s, m)
		root.add_child(mi)
		print("shader ", path, " uniforms: ", m.shader.get_shader_uniform_list().size())


func _process(_d: float) -> bool:
	frames += 1
	if frames == 6:
		print("rendered")
		quit()
	return false
