class_name VaporFX
extends Node3D
## Condensation on one plane (shaders/vapor.gdshader): the vapour cone that
## forms around the fuselage close to top speed and the vapour sheets over
## the wings in hard pulls. Shapes follow the touring plane's body and
## wing (PlaneModel). Jet drives the two intensities every frame.

var cone: MeshInstance3D
var wings: MeshInstance3D
var _mc: ShaderMaterial
var _mw: ShaderMaterial
var _kc := 0.0
var _kw := 0.0


func setup(_pi: int = 0) -> void:
	for c in get_children():
		c.queue_free()
	var shader: Shader = preload("res://shaders/vapor.gdshader")
	_mc = ShaderMaterial.new()
	_mc.shader = shader
	_mc.set_shader_parameter("noise3d", Gfx.cloud_noise3d)
	_mc.set_shader_parameter("flow", 4.0)
	_mw = _mc.duplicate()
	_mw.set_shader_parameter("flow", 2.5)
	_mc.set_shader_parameter("cone", true)
	# cone: from the canopy back to behind the wing, around the fuselage
	var p0 := PlaneModel.local(Vector3(0.0, 0.15, -1.8))
	var p1 := PlaneModel.local(Vector3(0.0, 0.1, 1.6))
	var r0 := PlaneModel.local(Vector3(0.65 * 1.25, 0, 0)).x
	var r1 := PlaneModel.local(Vector3(SPAN * 0.55, 0, 0)).x
	cone = _mesh_node(_cone(p0, p1, r0, r1), _mc)
	# wing sheets: just above both wings, root to 85 % span, trailing a bit
	wings = _mesh_node(_wing_sheet(), _mw)
	set_k(0.0, 0.0)


## The touring plane's wing (its own metres): half span, half chord at the
## root and the tip, the chord's centre along the body.
const SPAN := 5.22
const CHORD_ROOT := 1.22
const CHORD_TIP := 0.6
const WING_Z := -1.03


func _mesh_node(m: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	add_child(mi)
	return mi


func _cone(p0: Vector3, p1: Vector3, r0: float, r1: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 20
	var rows := 4
	for j in rows:
		for i in seg:
			var quad: Array[Vector2] = [Vector2(i, j), Vector2(i + 1, j), Vector2(i + 1, j + 1), Vector2(i, j + 1)]
			var pts: Array[Vector3] = []
			var uvs: Array[Vector2] = []
			var nrm: Array[Vector3] = []
			for q in quad:
				var t := q.y / rows
				var ang := q.x / seg * TAU
				# a bell, not a straight cone: it swells, then hugs the body
				var r := lerpf(r0, r1, sqrt(t))
				var c := p0.lerp(p1, t)
				var dir := Vector3(cos(ang), sin(ang) * 0.8, 0.0)
				pts.append(c + dir * r)
				uvs.append(Vector2(q.x / seg, t))
				nrm.append(dir.normalized())
			for idx in [0, 1, 2, 0, 2, 3]:
				st.set_normal(nrm[idx])
				st.set_uv(uvs[idx])
				st.add_vertex(pts[idx])
	return st.commit()


func _wing_sheet() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [-1.0, 1.0]:
		var cols := 6
		for i in cols:
			for j in 3:
				var corners: Array[Vector2] = [Vector2(i, j), Vector2(i + 1, j), Vector2(i + 1, j + 1), Vector2(i, j + 1)]
				var pts: Array[Vector3] = []
				var uvs: Array[Vector2] = []
				for q in corners:
					var s := lerpf(0.17, 0.85, q.x / cols)
					var x := SPAN * s
					var hc := lerpf(CHORD_ROOT, CHORD_TIP, s)
					var t := q.y / 3.0
					# from the leading edge back past the trailing edge
					var z := WING_Z - hc + t * (hc * 2.0 + 1.4)
					var y := -0.33 + 0.105 * x + 0.22 + t * 0.15
					pts.append(PlaneModel.local(Vector3(side * x, y, z)))
					uvs.append(Vector2(s, t))
				for idx in [0, 1, 2, 0, 2, 3]:
					st.set_normal(Vector3.UP)
					st.set_uv(uvs[idx])
					st.add_vertex(pts[idx])
	return st.commit()


## Cone (near top speed) and wing vapour (hard pull) intensities 0..1.
func set_k(kc: float, kw: float) -> void:
	_kc = lerpf(_kc, kc, 0.15)
	_kw = lerpf(_kw, kw, 0.2)
	if cone == null:
		return
	cone.visible = _kc > 0.01
	wings.visible = _kw > 0.01
	_mc.set_shader_parameter("k", _kc)
	_mw.set_shader_parameter("k", _kw)
