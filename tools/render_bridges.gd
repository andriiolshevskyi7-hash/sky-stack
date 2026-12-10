extends SceneTree
## Renders the bridges (BridgeKit) as the sheet draws them (side, from
## above, three-quarter; whole and ruined) to PNGs for the comparison with
## bridges_kit_01.png. Needs a window (xvfb):
## godot --script res://tools/render_bridges.gd -- OUTDIR [lod] [lights]

var out := "/tmp"
var lod := 0
var mi: MeshInstance3D
var cam: Camera3D
var jobs := []
var frame := 0
var lit := 0.0
## the drawing's own length in units, and the unit the ruined one breaks
const SHOW := {"truss": [1, 0], "conc": [4, 2], "stone": [3, 1], "pont": [5, 2]}


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		out = a[0]
	if a.size() > 1:
		lod = int(a[1])
	lit = float(a[2]) if a.size() > 2 else 0.0
	RenderingServer.global_shader_parameter_set("style_pal", _pal())
	RenderingServer.global_shader_parameter_set("night", 0.0)
	RenderingServer.global_shader_parameter_set("overcast", 0.0)
	RenderingServer.global_shader_parameter_set("fog_far", 0.0)
	RenderingServer.global_shader_parameter_set("sun_col", Vector3(1, 1, 1))
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.93, 0.92, 0.9)
	root.add_child(env)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	root.add_child(cam)
	mi = MeshInstance3D.new()
	root.add_child(mi)
	for k: String in SHOW:
		for r in 2:
			for vi in 3:
				jobs.append([k, r, vi])


func _pal() -> ImageTexture:
	var p := StylePalette.day()
	var img := Image.create(StylePalette.N, 1, false, Image.FORMAT_RGB8)
	for i in p.size():
		img.set_pixel(i, 0, p[i])
	return ImageTexture.create_from_image(img)


func _process(_d: float) -> bool:
	if jobs.is_empty():
		return true
	var j: Array = jobs[0]
	if frame == 0:
		var k: String = j[0]
		var sh: Array = SHOW[k]
		mi.mesh = BridgeKit.mesh(k, int(sh[0]), int(sh[1]) if int(j[1]) == 1 else -1, lod)
		var mat := BridgeKit.material(k)
		mat.set_shader_parameter("lights", lit)
		mi.material_override = mat
		var bb: AABB = mi.mesh.get_aabb()
		var yaw: float = [0.0, 0.0, 28.0][j[2]]
		var pitch: float = [0.0, -89.9, -30.0][j[2]]
		cam.rotation = Vector3(deg_to_rad(pitch), deg_to_rad(yaw), 0.0)
		var c := Vector3(0.0, bb.get_center().y, 0.0)
		cam.position = c + cam.global_transform.basis.z * 2000.0
		cam.far = 5000.0
		cam.size = bb.size.x * 0.82
		var sd := Vector3(-0.65, 0.55, 0.5).normalized()
		RenderingServer.global_shader_parameter_set("sun_dir", sd)
		RenderingServer.global_shader_parameter_set("cam_pos", cam.position)
	frame += 1
	if frame == 6:
		var img := root.get_viewport().get_texture().get_image()
		img.save_png("%s/%s_%d_%d.png" % [out, j[0], j[1], j[2]])
		jobs.pop_front()
		frame = 0
	return false
