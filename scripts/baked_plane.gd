class_name BakedPlane
extends Node3D
## A plane baked offline (tools/bake/plane_*.py -> assets/planes/<id>): the
## smooth airframe with its painted texture atlas, see-through canopy with
## frames, a thin dark outline, the spinning spinner and propeller disc, and
## the ailerons / elevators / rudder deflecting with the plane's own rotation
## rates (same API as VoxelModel, so player and bots use either).

const DIR := "res://assets/planes/%s/"
const PARTS := ["body", "ail_l", "ail_r", "elev", "rudder", "spinner", "canopy"]

static var _cache := {}

var parts := {}
var prop: MeshInstance3D
var spinner: MeshInstance3D
var _hinges := {}
var _prev := Basis.IDENTITY
var _defl := Vector3.ZERO
var _mat: ShaderMaterial
var _spin := 0.0


static func exists(id: String) -> bool:
	return ResourceLoader.exists((DIR % id) + "body.obj")


## The plane for a team on the baked maps: the Luftwaffe (team 0) flies the
## Bf 109, the VVS (team 1) the Yak-9 once it is baked.
static func id_for_team(team: int) -> String:
	if team == 1 and exists("yak9"):
		return "yak9"
	return "bf109"


static func _load(id: String) -> Dictionary:
	if not _cache.has(id):
		var d := {}
		for p: String in PARTS:
			d[p] = load((DIR % id) + p + ".obj")
		var f := FileAccess.open((DIR % id) + "meta.json", FileAccess.READ)
		d["meta"] = JSON.parse_string(f.get_as_text()) if f != null else {}
		var paint: Texture2D = load((DIR % id) + "paint.png")
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/plane_baked.gdshader")
		m.set_shader_parameter("paint", paint)
		d["mat"] = m
		var g := ShaderMaterial.new()
		g.shader = preload("res://shaders/plane_baked_glass.gdshader")
		g.set_shader_parameter("paint", paint)
		g.render_priority = 1
		d["glass"] = g
		var ol := ShaderMaterial.new()
		ol.shader = preload("res://shaders/voxel_outline.gdshader")
		ol.set_shader_parameter("model_scale", VoxelPlane.SCALE)
		d["outline"] = ol
		_cache[id] = d
	return _cache[id]


func setup(team: int, id := "") -> BakedPlane:
	if id == "":
		id = id_for_team(team)
	var d := _load(id)
	scale = Vector3.ONE * VoxelPlane.SCALE
	_mat = (d["mat"] as ShaderMaterial).duplicate()
	var meta: Dictionary = d["meta"]
	for p: String in PARTS:
		var mi := MeshInstance3D.new()
		mi.name = p
		mi.mesh = d[p]
		mi.material_override = d["glass"] if p == "canopy" else _mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		parts[p] = mi
		if p == "body":
			var o := MeshInstance3D.new()
			o.mesh = d[p]
			o.material_override = d["outline"]
			o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.add_child(o)
	var hs: Dictionary = meta.get("hinges", {})
	for k: String in hs:
		var h: Array = hs[k]
		_hinges[k] = [Vector3(h[0][0], h[0][1], h[0][2]), Vector3(h[1][0], h[1][1], h[1][2]).normalized()]
	spinner = parts["spinner"]
	var pp: Array = meta.get("prop", [0, 0, -3.0])
	prop = MeshInstance3D.new()
	var q := QuadMesh.new()
	var r := float(meta.get("prop_radius", 1.5))
	q.size = Vector2(r * 2.0, r * 2.0)
	prop.mesh = q
	var pm := ShaderMaterial.new()
	pm.shader = preload("res://shaders/prop_disc.gdshader")
	pm.render_priority = 1
	prop.material_override = pm
	prop.position = Vector3(pp[0], pp[1], pp[2] - 0.05)
	prop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(prop)
	return self


## Call every frame with the plane's (unscaled) orientation.
func animate(b: Basis, delta: float, flash: float = 0.0) -> void:
	basis = b.scaled(Vector3.ONE * VoxelPlane.SCALE)
	if delta > 0.0:
		var rr := (_prev.inverse() * b).orthonormalized()
		var e := rr.get_euler()
		var rate := Vector3(e.z, e.x, e.y) / delta # roll, pitch, yaw
		var want := Vector3(clampf(rate.x * 0.25, -0.38, 0.38), clampf(-rate.y * 0.5, -0.35, 0.35), clampf(-rate.z * 0.6, -0.35, 0.35))
		_defl = _defl.lerp(want, clampf(delta * 8.0, 0.0, 1.0))
		_spin = fmod(_spin + delta * 40.0, TAU)
	_prev = b
	_hinge("ail_l", -_defl.x)
	_hinge("ail_r", _defl.x)
	_hinge("elev", _defl.y)
	_hinge("rudder", _defl.z)
	spinner.transform = Transform3D(Basis(Vector3.BACK, _spin), Vector3.ZERO)
	_mat.set_shader_parameter("flash", flash)


func _hinge(k: String, ang: float) -> void:
	if not _hinges.has(k):
		return
	var p: Vector3 = _hinges[k][0]
	var rb := Basis(_hinges[k][1], ang)
	(parts[k] as MeshInstance3D).transform = Transform3D(rb, p - rb * p)
