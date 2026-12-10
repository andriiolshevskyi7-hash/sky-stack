extends SceneTree
## Renders every airfield-kit model (AirfieldKit) from the sheet's three
## views (front, side, from above at an angle) to PNGs for the comparison
## with airfield_kit_01.png. Needs a window (xvfb):
## godot --script res://tools/render_airfield.gd -- OUTDIR [lod] [lights] [kinds,csv]
## (views 0 front, 1 side, 2 from above at an angle, 3 straight down)

var out := "/tmp"
var lod := 0
var mi: MeshInstance3D
var cam: Camera3D
var jobs := []
var frame := 0
var lit := 0.0


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		out = a[0]
	if a.size() > 1:
		lod = int(a[1])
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
	lit = float(a[2]) if a.size() > 2 else 0.0
	root.add_child(mi)
	var only: PackedStringArray = a[3].split(",") if a.size() > 3 else PackedStringArray(AirfieldKit.KINDS)
	for k: String in AirfieldKit.KINDS:
		if not only.has(k):
			continue
		for vi in 4:
			jobs.append([k, vi])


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
		mi.mesh = AirfieldKit.mesh(k, lod)
		var mat := AirfieldKit.material(k, load("res://shaders/airfield_kit.gdshader"))
		mat.set_shader_parameter("lights", lit)
		mi.material_override = mat
		var bb: AABB = mi.mesh.get_aabb()
		var s := Vector2(maxf(bb.size.x, bb.size.z), bb.end.y)
		# (the sheet's views: front, the side, from above at an angle; the
		# light from the upper left as there)
		# (and straight down: the roofs as a plane sees them)
		var yaw: float = [0.0, -90.0, -35.0, 0.0][j[1]]
		var pitch: float = [-6.0, -6.0, -32.0, -89.9][j[1]]
		mi.rotation = Vector3(0.0, deg_to_rad(yaw), 0.0)
		cam.rotation = Vector3(deg_to_rad(pitch), 0.0, 0.0)
		var c := Vector3(0.0, s.y * 0.5, 0.0)
		cam.position = c + cam.global_transform.basis.z * 500.0
		cam.size = maxf(s.x * 1.25, s.y * 1.6)
		var sd := Vector3(-0.65, 0.55, 0.5).normalized()
		RenderingServer.global_shader_parameter_set("sun_dir", sd)
		RenderingServer.global_shader_parameter_set("cam_pos", cam.position)
	frame += 1
	if frame == 6:
		var img := root.get_viewport().get_texture().get_image()
		img.save_png("%s/%s_%d.png" % [out, j[0], j[1]])
		jobs.pop_front()
		frame = 0
	return false
