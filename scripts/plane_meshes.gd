class_name PlaneMeshes
extends RefCounted
## Plane meshes made in Sculta (tools/models/*.sculta -> assets/planes/*.glb),
## converted once into the touring plane's frame (nose -z, up +y, span x,
## metres) with the part in UV.x and its base colour in COLOR, drawn by
## shaders/plane_paint.gdshader.

const PATHS := {"fighter": "res://assets/planes/fighter.glb"}
## parts by the Sculta colour name: 0 body, 1 spinner, 2 glass, 3 propeller
const PARTS := {"rgb_0.85_0.75_0.35": 1, "rgb_0.35_0.62_0.78": 2, "rgb_0.12_0.12_0.12": 3}

static var _cache := {}


static func mesh(kind: String) -> ArrayMesh:
	if _cache.has(kind):
		return _cache[kind]
	var scene: Node = (load(PATHS[kind]) as PackedScene).instantiate()
	var src: MeshInstance3D = scene.find_children("*", "MeshInstance3D", true, false)[0]
	# glTF: nose +x -> the game's -z (a quarter turn about y)
	var turn := Basis(Vector3.UP, PI * 0.5) * src.transform.basis
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var m: Mesh = src.mesh
	for s in m.get_surface_count():
		var mat := m.surface_get_material(s)
		var key := mat.resource_name if mat != null else ""
		var part: int = PARTS.get(key, 0)
		var col := _colour(key)
		var arr := m.surface_get_arrays(s)
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var count := idx.size() if not idx.is_empty() else vs.size()
		for i in count:
			var v := vs[idx[i]] if not idx.is_empty() else vs[i]
			st.set_color(col)
			st.set_uv(Vector2(part, 0))
			st.add_vertex(turn * v)
	scene.free()
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/plane_paint.gdshader")
	st.set_material(material)
	var out := st.commit()
	_cache[kind] = out
	return out


## "rgb_0.27_0.50_0.48" -> that colour (sRGB, as written in the model).
static func _colour(key: String) -> Color:
	var p := key.split("_")
	if p.size() == 4:
		return Color(float(p[1]), float(p[2]), float(p[3]))
	return Color(0.5, 0.5, 0.5)
