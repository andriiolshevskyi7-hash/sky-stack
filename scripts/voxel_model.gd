class_name VoxelModel
extends Node3D
## One voxel propeller fighter in the world (VoxelPlane meshes): airframe,
## see-through canopy, a dark outline, the spinning propeller disc, and the
## control surfaces deflecting with the plane's own rotation (ailerons with
## the roll rate, elevators with the pitch rate, rudder with the yaw rate),
## so player and bots both look alive. Team colours by palette.

const PAL_BLUE := [Color(0.34, 0.4, 0.29), Color(0.23, 0.29, 0.21), Color(0.6, 0.68, 0.76), Color(0.86, 0.7, 0.2),
	Color(0.1, 0.15, 0.17), Color(0.17, 0.19, 0.16), Color(0.22, 0.18, 0.16), Color(0.18, 0.22, 0.16),
	Color(0.92, 0.92, 0.9), Color(0.13, 0.25, 0.6), Color(0.92, 0.92, 0.9), Color(0.08, 0.08, 0.08),
	Color(0.33, 0.25, 0.17), Color(0.9, 0.15, 0.1), Color(0.15, 0.85, 0.3), Color(0.88, 0.72, 0.2)]
const PAL_RED := [Color(0.46, 0.39, 0.27), Color(0.3, 0.32, 0.23), Color(0.64, 0.64, 0.62), Color(0.7, 0.17, 0.13),
	Color(0.1, 0.15, 0.17), Color(0.17, 0.17, 0.16), Color(0.22, 0.18, 0.16), Color(0.62, 0.15, 0.12),
	Color(0.92, 0.92, 0.9), Color(0.7, 0.12, 0.1), Color(0.92, 0.92, 0.9), Color(0.08, 0.08, 0.08),
	Color(0.33, 0.25, 0.17), Color(0.9, 0.15, 0.1), Color(0.15, 0.85, 0.3), Color(0.92, 0.92, 0.9)]

static var _mats := {}

var parts: Array[MeshInstance3D] = []
var _outlines: Array[MeshInstance3D] = []
var prop: MeshInstance3D
var _prev := Basis.IDENTITY
var _defl := Vector3.ZERO # roll, pitch, yaw deflection (radians)
var _mat: ShaderMaterial


static func _palette_mat(team: int) -> ShaderMaterial:
	if not _mats.has(team):
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/voxel_plane.gdshader")
		var pv := PackedVector3Array()
		for c: Color in (PAL_RED if team == 1 else PAL_BLUE):
			pv.append(Vector3(c.r, c.g, c.b))
		m.set_shader_parameter("pal", pv)
		_mats[team] = m
	return _mats[team]


func setup(team: int) -> VoxelModel:
	var ms := VoxelPlane.meshes()
	scale = Vector3.ONE * VoxelPlane.SCALE
	_mat = _palette_mat(team).duplicate()
	var glass := ShaderMaterial.new()
	glass.shader = preload("res://shaders/voxel_glass.gdshader")
	var ol := ShaderMaterial.new()
	ol.shader = preload("res://shaders/voxel_outline.gdshader")
	ol.set_shader_parameter("model_scale", VoxelPlane.SCALE)
	for i in VoxelPlane.PARTS:
		var mi := MeshInstance3D.new()
		mi.mesh = ms[i]
		mi.material_override = glass if i == VoxelPlane.CANOPY else _mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		parts.append(mi)
		if i == VoxelPlane.BODY:
			var o := MeshInstance3D.new()
			o.mesh = ms[i]
			o.material_override = ol
			o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.add_child(o)
			_outlines.append(o)
	prop = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(3.3, 3.3)
	prop.mesh = q
	var pm := ShaderMaterial.new()
	pm.shader = preload("res://shaders/prop_disc.gdshader")
	pm.render_priority = 1
	prop.material_override = pm
	prop.position = Vector3(0, 0.08, -4.2)
	prop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(prop)
	return self


## Call every frame after setting this node's basis (unscaled orientation).
func animate(b: Basis, delta: float, flash: float = 0.0) -> void:
	basis = b.scaled(Vector3.ONE * VoxelPlane.SCALE)
	if delta > 0.0:
		# rotation since last frame in the plane's own frame -> rates
		var r := (_prev.inverse() * b).orthonormalized()
		var e := r.get_euler()
		var rate := Vector3(e.z, e.x, e.y) / delta # roll, pitch, yaw
		var want := Vector3(clampf(rate.x * 0.25, -0.38, 0.38), clampf(-rate.y * 0.5, -0.35, 0.35), clampf(-rate.z * 0.6, -0.35, 0.35))
		_defl = _defl.lerp(want, clampf(delta * 8.0, 0.0, 1.0))
	_prev = b
	_hinge(VoxelPlane.AIL_L, -_defl.x)
	_hinge(VoxelPlane.AIL_R, _defl.x)
	_hinge(VoxelPlane.ELEV, _defl.y)
	_hinge(VoxelPlane.RUDDER, _defl.z)
	_mat.set_shader_parameter("flash", flash)


func _hinge(i: int, ang: float) -> void:
	var h: Array = VoxelPlane.hinges[i]
	var p: Vector3 = h[0]
	var rb := Basis(h[1], ang)
	parts[i].transform = Transform3D(rb, p - rb * p)
