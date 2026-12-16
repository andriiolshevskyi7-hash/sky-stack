extends Node3D
## mountain_01: the supplied painted mountain (assets/mountain_01, the pack's
## mesh and textures as they are), standing on the grassland west of the
## capital, ~2000 m high. Its shape is never touched:
## - three LODs (LOD0 = the pack's geometry; LOD1/LOD2 = Godot's
##   meshoptimizer chain, borders locked: tools/mountain_test/build_mountain_01.gd);
## - the pack's material (tex_main by UV, tex_side by UV2, mixed by the
##   vertex colour's red) plus the game's aerial haze and valley mist
##   (shaders/mountain_01.gdshader);
## - the ground round it: the map's height, detail and groves patched by the
##   offline bake (the ground under the mountain levelled to the foot's
##   height and blended out over PAD metres, a ring of firs round the foot),
##   blitted over the map's images before they are uploaded;
## - the collision: the mountain's top over a 17 m grid, maxed into
##   MountainWorld.height() (the planes crash on it, the bots and the free
##   camera keep above it);
## - a low mist lying on the ground round the foot.
const DIR := "res://assets/mountain_01/"
const ENABLED := true
const SITE := Vector2(-5000.0, -6500.0) # world x, z of the model's origin
const YAW := 0.42 # radians: the front (+z, tex_front) turned towards the airfield
const SCALE := 910.0 # model units -> metres (2.196 units high -> ~2000 m)
const SINK := 25.0 # metres the foot stands below the levelled ground
const PAD := 1200.0 # metres over which the levelled ground blends back
const FIRS := 380.0 # metres: the ring of firs round the foot
const MIST := 650.0 # metres: the ground mist's reach out from the foot
const LOD_ENDS := [6000.0, 12000.0] # LOD0 to LOD1, LOD1 to LOD2 (from the centre)
const PARTS := {
	"back_left": ["tex_back", "tex_left"], "back_right": ["tex_back", "tex_right"],
	"front_left": ["tex_front", "tex_left"], "front_right": ["tex_front", "tex_right"],
}

## the field (model-local metres, grid aligned with the model): the top of
## the surface above the model's base (-1000 = no mountain) and the distance
## out from its outline (0 inside)
var fw := 0
var fh := 0
var f_origin := Vector2.ZERO
var f_cell := 1.0
var tops := PackedFloat32Array()
var dists := PackedFloat32Array()
var foot := 0.0 # world y of the levelled ground at the foot
var base_y := 0.0 # world y of the model's base
var reach := 0.0 # the field's radius from SITE
var lods: Array[MeshInstance3D] = []
var mats: Array[ShaderMaterial] = []
var mist_mi: MeshInstance3D


func load_field() -> bool:
	if not ResourceLoader.exists(DIR + "mountain_01_field.res"):
		return false
	var img: Image = load(DIR + "mountain_01_field.res")
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "mountain_01_site.json"))
	fw = img.get_width()
	fh = img.get_height()
	var d := img.get_data().to_float32_array()
	tops.resize(fw * fh)
	dists.resize(fw * fh)
	for i in fw * fh:
		tops[i] = d[i * 2]
		dists[i] = d[i * 2 + 1]
	f_origin = Vector2(meta["origin"][0], meta["origin"][1])
	f_cell = meta["cell"]
	foot = meta.get("foot", 0.0)
	base_y = foot - SINK
	reach = (Vector2(fw, fh) * f_cell * 0.5 + (f_origin + Vector2(fw, fh) * f_cell * 0.5).abs()).length()
	return true


## world x, z -> the model's local x, z (metres)
static func to_local2(x: float, z: float) -> Vector2:
	var d := Vector2(x, z) - SITE
	var c := cos(YAW)
	var s := sin(YAW)
	return Vector2(d.x * c - d.y * s, d.x * s + d.y * c)


static func to_world2(l: Vector2) -> Vector2:
	var c := cos(YAW)
	var s := sin(YAW)
	return SITE + Vector2(l.x * c + l.y * s, -l.x * s + l.y * c)


## (top above the base or -1000, distance out from the outline) at a world
## point; the top: the highest of the four cells round it (conservative,
## for the collision), the distance bilinear
func sample(x: float, z: float) -> Vector2:
	var l := to_local2(x, z)
	var u := (l.x - f_origin.x) / f_cell
	var v := (l.y - f_origin.y) / f_cell
	if u < 0.0 or v < 0.0 or u > fw - 1.001 or v > fh - 1.001:
		return Vector2(-1000.0, 1e9)
	var x0 := int(u)
	var y0 := int(v)
	var fx := u - x0
	var fy := v - y0
	var i := y0 * fw + x0
	var t := maxf(maxf(tops[i], tops[i + 1]), maxf(tops[i + fw], tops[i + fw + 1]))
	var dd := lerpf(lerpf(dists[i], dists[i + 1], fx), lerpf(dists[i + fw], dists[i + fw + 1], fx), fy)
	if t > -999.0 and tops[i] > -999.0 and tops[i + 1] > -999.0 and tops[i + fw] > -999.0 and tops[i + fw + 1] > -999.0:
		# (all four on the mountain: bilinear, then lifted by the cell's
		# spread so a ridge between the samples is never under-cut)
		var b := lerpf(lerpf(tops[i], tops[i + 1], fx), lerpf(tops[i + fw], tops[i + fw + 1], fx), fy)
		t = minf(t, b + 0.5 * (t - b) + 4.0)
	return Vector2(t, dd)


## The mountain's surface height at a world point (-INF off it).
func top(x: float, z: float) -> float:
	if absf(x - SITE.x) > reach or absf(z - SITE.y) > reach:
		return -INF
	var s := sample(x, z)
	if s.x <= -999.0:
		return -INF
	return base_y + s.x


## Blits the offline patch over one of the map's images ("height",
## "detail", "groves"), before it is uploaded and read back for the CPU.
static func patch_map(img: Image, kind: String) -> void:
	var path := DIR + "mountain_01_pad_%s.res" % kind
	if not ENABLED or img == null or not ResourceLoader.exists(path):
		return
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "mountain_01_site.json"))
	var at: Array = meta["pad_" + kind]
	var patch: Image = load(path)
	if patch.get_format() != img.get_format():
		patch = patch.duplicate()
		patch.convert(img.get_format())
	img.blit_rect(patch, Rect2i(Vector2i.ZERO, patch.get_size()), Vector2i(int(at[0]), int(at[1])))


func build(mw: Node3D) -> void:
	var tex := {}
	for t in ["tex_front", "tex_back", "tex_left", "tex_right"]:
		tex[t] = MountainWorld.ground_texture(DIR + t + ".jpg")
	var meshes: Array[ArrayMesh] = []
	for k in 3:
		meshes.append(load(DIR + "mountain_01_lod%d.res" % k))
	var shader := preload("res://shaders/mountain_01.gdshader")
	for s in meshes[0].get_surface_count():
		var part := meshes[0].surface_get_name(s)
		var m := ShaderMaterial.new()
		m.shader = shader
		m.set_shader_parameter("tex_main", tex[PARTS[part][0]])
		m.set_shader_parameter("tex_side", tex[PARTS[part][1]])
		m.set_shader_parameter("foot_y", foot)
		mw.set_detail_params(m)
		mats.append(m)
	var ranges := [0.0, LOD_ENDS[0], LOD_ENDS[1], 0.0]
	for k in 3:
		var mi := MeshInstance3D.new()
		mi.name = "Mountain01_LOD%d" % k
		mi.mesh = meshes[k]
		for s in meshes[k].get_surface_count():
			mi.set_surface_override_material(s, mats[s])
		mi.position = Vector3(SITE.x, base_y, SITE.y)
		mi.rotation.y = YAW
		mi.scale = Vector3.ONE * SCALE
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_begin = ranges[k]
		mi.visibility_range_end = ranges[k + 1]
		mi.visibility_range_begin_margin = 150.0 if k > 0 else 0.0
		mi.visibility_range_end_margin = 150.0 if k < 2 else 0.0
		add_child(mi)
		lods.append(mi)
	_build_mist(mw)


## The low mist lying round the foot: a sheet a few metres over the ground,
## its opacity by the distance from the outline (and over the sunk foot).
func _build_mist(mw: Node3D) -> void:
	var step := 4
	var nx := int(fw / step) + 1
	var nz := int(fh / step) + 1
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	for zi in nz:
		for xi in nx:
			var l := f_origin + Vector2(mini(xi * step, fw - 1), mini(zi * step, fh - 1)) * f_cell
			var w := to_world2(l)
			var s := sample(w.x, w.y)
			var a := 0.0
			if s.x > -999.0:
				a = 1.0 - smoothstep(SINK + 10.0, SINK + 140.0, s.x)
			else:
				a = 1.0 - smoothstep(0.0, MIST, s.y)
			verts.append(Vector3(w.x, mw.call("height", w.x, w.y) + 7.0, w.y))
			cols.append(Color(1, 1, 1, a))
	var idx := PackedInt32Array()
	for zi in nz - 1:
		for xi in nx - 1:
			var i := zi * nx + xi
			if cols[i].a + cols[i + 1].a + cols[i + nx].a + cols[i + nx + 1].a <= 0.0:
				continue
			idx.append_array([i, i + 1, i + nx, i + 1, i + nx + 1, i + nx])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mist_mi = MeshInstance3D.new()
	mist_mi.name = "Mountain01_Mist"
	mist_mi.mesh = mesh
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/mountain_01_mist.gdshader")
	mw.set_detail_params(m)
	mist_mi.material_override = m
	mist_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mist_mi)


func triangles() -> Array:
	var out := []
	for mi in lods:
		var n := 0
		for s in mi.mesh.get_surface_count():
			n += (mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		out.append(n)
	return out
