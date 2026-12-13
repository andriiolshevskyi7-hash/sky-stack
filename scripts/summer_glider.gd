extends RefCounted
## A shared display mesh for the little red touring plane. Each section
## describes an ellipse along the fuselage, span or vertical tail.
static var _mesh: ArrayMesh
const RINGS := 32

static func mesh() -> ArrayMesh:
	if _mesh != null:
		return _mesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Body, spinner and glazed cockpit
	_loft(st, 0, [[-4.05,.44,.44,.1],[-3.85,.56,.54,.1],[-3.35,.61,.6,.1],
		[-2,.62,.65,.1],[-1,.59,.65,.1],[0,.51,.56,.14],[2,.31,.38,.26],
		[3.6,.15,.25,.37],[4.3,.04,.08,.42],[4.33,0,0,.42]])
	_loft(st, 1, [[-4.65,.01,.01,.1],[-4.5,.23,.23,.1],[-4.28,.34,.34,.1],[-4,.36,.36,.1]])
	_loft(st, 2, [[-2.1,.19,.15,.6],[-1.66,.44,.55,.59],[-1.29,.49,.65,.58],
		[-.62,.49,.64,.56],[-.15,.42,.51,.55],[.55,.25,.19,.55],[.86,.02,.03,.55]])
	for side in [-1, 1]:
		_loft(st, 3, [[0,1.22,.19,-1.03],[1,1.2,.18,-1.03],[3.6,1,.13,-1.08],
			[4.45,.81,.1,-1.1],[4.92,.56,.08,-1.1],[5.16,.27,.05,-1.1],[5.22,.01,.01,-1.1]], side)
		_loft(st, 4, [[0,.68,.095,3.54],[1,.59,.08,3.6],[1.56,.36,.06,3.68],[1.79,.02,.01,3.7]], side)
	_loft(st, 5, [[.39,.83,.11,3.58],[1,.61,.09,3.76],[1.62,.49,.07,3.85],
		[1.9,.34,.055,3.87],[2,.01,.01,3.9]])
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/summer_glider.gdshader")
	st.set_material(material)
	_mesh = st.commit()
	return _mesh

static func _loft(st: SurfaceTool, part: int, sections: Array, side := 1) -> void:
	var previous: Array[Vector3] = []
	for row: Array in sections:
		var ring: Array[Vector3] = []
		var t: float = row[0]
		for i in RINGS:
			var a := TAU*i/RINGS
			var u: float = row[1]*cos(a)
			var v: float = row[2]*sin(a)
			var p := Vector3(u,row[3]+v,t)
			if part == 3 or part == 4:
				p = Vector3(t*side, v+(-0.33+0.105*t if part == 3 else 0.62),row[3]+u)
			elif part == 5:
				p = Vector3(v,t,row[3]+u)
			ring.append(p)
		if not previous.is_empty():
			for i in RINGS:
				var j := (i+1)%RINGS
				for point: Vector3 in [previous[i],previous[j],ring[i],ring[i],previous[j],ring[j]]:
					st.set_uv(Vector2(part,0))
					st.add_vertex(point)
		previous = ring
