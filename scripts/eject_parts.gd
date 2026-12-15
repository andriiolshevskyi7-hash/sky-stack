class_name EjectParts
extends RefCounted
## The ejection's parts (Main._on_ejected), as small painted 3D shapes in
## game units: the pilot, the rocket seat, the parachute and the canopy
## glass that spins away.


static func _mat(paint: Color, alpha := 1.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/eject_part.gdshader")
	m.set_shader_parameter("paint", Vector3(paint.r, paint.g, paint.b))
	m.set_shader_parameter("alpha", alpha)
	return m


static func _node(mesh: Mesh, paint: Color, alpha := 1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _mat(paint, alpha)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## The pilot in a flight suit: body and helmet.
static func pilot() -> Node3D:
	var root := Node3D.new()
	var body := CapsuleMesh.new()
	body.radius = 2.2
	body.height = 8.0
	var b := _node(body, Color(0.42, 0.45, 0.32))
	root.add_child(b)
	var head := SphereMesh.new()
	head.radius = 1.6
	head.height = 3.2
	var h := _node(head, Color(0.86, 0.82, 0.72))
	h.position = Vector3(0, 5.4, 0)
	root.add_child(h)
	return root


## The rocket seat: back and seat pan.
static func seat() -> Node3D:
	var root := Node3D.new()
	var back := BoxMesh.new()
	back.size = Vector3(6.0, 9.0, 1.6)
	var bk := _node(back, Color(0.24, 0.26, 0.28))
	bk.position = Vector3(0, 1.0, 2.4)
	root.add_child(bk)
	var pan := BoxMesh.new()
	pan.size = Vector3(6.0, 1.4, 5.0)
	var pn := _node(pan, Color(0.3, 0.32, 0.34))
	pn.position = Vector3(0, -3.0, 0)
	root.add_child(pn)
	return root


## The canopy: an orange and white dome on its lines.
static func chute() -> Node3D:
	var root := Node3D.new()
	var dome := SphereMesh.new()
	dome.radius = 22.0
	dome.height = 24.0
	dome.is_hemisphere = true
	dome.radial_segments = 16
	dome.rings = 6
	var d := _node(dome, Color(0.98, 0.52, 0.18))
	d.position = Vector3(0, 18.0, 0)
	root.add_child(d)
	var band := CylinderMesh.new()
	band.top_radius = 21.0
	band.bottom_radius = 22.2
	band.height = 3.0
	band.radial_segments = 16
	band.cap_top = false
	band.cap_bottom = false
	var bd := _node(band, Color(0.97, 0.95, 0.9))
	bd.position = Vector3(0, 19.5, 0)
	root.add_child(bd)
	return root


## The canopy glass with its frame.
static func canopy() -> Node3D:
	var root := Node3D.new()
	var glass := SphereMesh.new()
	glass.radius = 3.0
	glass.height = 3.0
	glass.is_hemisphere = true
	var g := _node(glass, Color(0.55, 0.78, 0.9), 0.75)
	g.scale = Vector3(1.0, 1.0, 2.2)
	root.add_child(g)
	return root
