class_name VoxelModel
extends Node3D
## One voxel propeller plane in the world (VoxelPlane meshes: Bf 109,
## Fw 190, Yak-9, Il-2, Pe-8 - neutral, no insignia): airframe, see-through
## canopy, a dark outline, the spinning propeller discs, and the control
## surfaces deflecting with the plane's own rotation (ailerons with the roll
## rate, elevators with the pitch rate, rudder with the yaw rate), so player
## and bots both look alive. Coarse meshes far away (LOD).

## Materials: CAMO_A, CAMO_B, UNDER, ACCENT (weapons steel), GLASS, FRAME,
## EXHAUST, SPINNER, INS_OUT (bombs), INS_IN (warheads), SPIN_TIP, DARK,
## PILOT, NAV_R, NAV_G, BAND (mottle).
## Luftwaffe-style greys: dark grey / grey over light blue-grey.
const PAL_LW := [Color(0.17, 0.18, 0.2), Color(0.26, 0.27, 0.3), Color(0.44, 0.49, 0.55), Color(0.27, 0.28, 0.3),
	Color(0.1, 0.15, 0.17), Color(0.14, 0.14, 0.15), Color(0.12, 0.1, 0.09), Color(0.13, 0.13, 0.14),
	Color(0.2, 0.21, 0.2), Color(0.11, 0.11, 0.12), Color(0.36, 0.37, 0.39), Color(0.07, 0.07, 0.07),
	Color(0.16, 0.14, 0.12), Color(0.9, 0.15, 0.1), Color(0.15, 0.85, 0.3), Color(0.33, 0.34, 0.36)]
## Soviet 1944 greys: dark grey waves over blue-grey, light grey-blue below.
const PAL_VVS := [Color(0.19, 0.21, 0.24), Color(0.3, 0.33, 0.38), Color(0.45, 0.51, 0.58), Color(0.27, 0.28, 0.3),
	Color(0.1, 0.15, 0.17), Color(0.15, 0.16, 0.17), Color(0.12, 0.1, 0.09), Color(0.15, 0.16, 0.17),
	Color(0.2, 0.21, 0.2), Color(0.11, 0.11, 0.12), Color(0.38, 0.4, 0.43), Color(0.07, 0.07, 0.07),
	Color(0.16, 0.14, 0.12), Color(0.9, 0.15, 0.1), Color(0.15, 0.85, 0.3), Color(0.35, 0.38, 0.43)]

static var _mats := {}

var parts: Array[MeshInstance3D] = []
var _outlines: Array[MeshInstance3D] = []
var prop: MeshInstance3D
var props: Array[MeshInstance3D] = []
var _prev := Basis.IDENTITY
var _defl := Vector3.ZERO # roll, pitch, yaw deflection (radians)
var _mat: ShaderMaterial
var kind := "bf109"
## LOD: fine meshes near the camera, coarse ones far away.
var _hi: Array = []
var _lo: Array = []
var _far := false
const LOD_FAR := 260.0


## Each type's own greys and blacks: [CAMO_A, CAMO_B, UNDER, BAND, SPINNER,
## SPIN_TIP] over the shared palette.
const TONES := {
	"bf109": [Color(0.13, 0.14, 0.15), Color(0.3, 0.31, 0.34), Color(0.44, 0.48, 0.53), Color(0.34, 0.35, 0.37), Color(0.13, 0.13, 0.14), Color(0.36, 0.37, 0.39)],
	"fw190": [Color(0.05, 0.05, 0.06), Color(0.42, 0.43, 0.45), Color(0.5, 0.52, 0.55), Color(0.09, 0.09, 0.1), Color(0.08, 0.08, 0.09), Color(0.45, 0.46, 0.48)],
	"yak9": [Color(0.09, 0.09, 0.1), Color(0.4, 0.41, 0.44), Color(0.52, 0.54, 0.58), Color(0.13, 0.13, 0.14), Color(0.3, 0.31, 0.33), Color(0.15, 0.15, 0.16)],
	"il2": [Color(0.05, 0.05, 0.06), Color(0.36, 0.37, 0.39), Color(0.45, 0.47, 0.5), Color(0.14, 0.14, 0.15), Color(0.11, 0.11, 0.12), Color(0.11, 0.11, 0.12)],
	"pe8": [Color(0.19, 0.2, 0.22), Color(0.29, 0.3, 0.32), Color(0.06, 0.06, 0.07), Color(0.12, 0.12, 0.13), Color(0.08, 0.08, 0.09), Color(0.08, 0.08, 0.09)],
}


static func _palette_mat(k: String) -> ShaderMaterial:
	if not _mats.has(k):
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/voxel_plane.gdshader")
		var pal: Array = PAL_LW.duplicate()
		var tn: Array = TONES.get(k, [])
		if tn.size() == 6:
			pal[0] = tn[0]
			pal[1] = tn[1]
			pal[2] = tn[2]
			pal[15] = tn[3]
			pal[7] = tn[4]
			pal[10] = tn[5]
		var pv := PackedVector3Array()
		for c: Color in pal:
			pv.append(Vector3(c.r, c.g, c.b))
		m.set_shader_parameter("pal", pv)
		_mats[k] = m
	return _mats[k]


## k: the type (VoxelPlane.KINDS); empty = by team.
func setup(team: int, k: String = "") -> VoxelModel:
	kind = k if k != "" else VoxelPlane.kind_for_team(team)
	var ms := VoxelPlane.meshes(kind)
	_hi = ms
	_lo = VoxelPlane.meshes(kind, true)
	scale = Vector3.ONE * VoxelPlane.SCALE
	_mat = _palette_mat(kind).duplicate()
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
	var pm := ShaderMaterial.new()
	pm.shader = preload("res://shaders/prop_disc.gdshader")
	pm.render_priority = 1
	for pp: Array in VoxelPlane.props(kind):
		var mi2 := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2.ONE * float(pp[1]) * 2.0
		mi2.mesh = q
		mi2.material_override = pm
		mi2.position = pp[0]
		mi2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi2)
		props.append(mi2)
	prop = props[0]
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
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam != null and _lo != _hi:
		var d := global_position.distance_to(cam.global_position)
		var lf := LOD_FAR * maxf(1.0, VoxelPlane.length_of(kind) / 9.0)
		var far := d > (lf * 1.1 if _far else lf * 0.9)
		if far != _far:
			_far = far
			var ms: Array = _lo if far else _hi
			for i in parts.size():
				parts[i].mesh = ms[i]
			for o in _outlines:
				o.mesh = ms[VoxelPlane.BODY]


func _hinge(i: int, ang: float) -> void:
	var h: Array = VoxelPlane.hinges[kind][i]
	var p: Vector3 = h[0]
	var rb := Basis(h[1], ang)
	parts[i].transform = Transform3D(rb, p - rb * p)
