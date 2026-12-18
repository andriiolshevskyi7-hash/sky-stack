class_name PlaneModel
extends Node3D
## A plane's look: the little red touring plane (SummerGlider's rounded
## mesh) or a model made in Sculta (PlaneMeshes: "fighter"), painted in the
## team's livery. Scaled to the game's plane size (GAME_LEN metres nose to
## tail); every model is about the touring plane's size. Real size now (a
## ~10 m wingspan): the mountains and the passes read at their true scale.

const GAME_LEN := 9.3
const SCALE := GAME_LEN / 9.3
## Wingspan in game metres (the mesh's tips at x = +-5.22).
const SPAN := 10.44 * SCALE

var body: MeshInstance3D
## The parked planes' landing gear (Airfield), shown on the ground.
var gear: MeshInstance3D
var team := 0
var kind := "tourer"


func setup(p_team: int = 0, p_kind := "tourer") -> PlaneModel:
	team = p_team
	body = MeshInstance3D.new()
	body.name = "Body"
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(body)
	set_kind(p_kind)
	return self


## Switch the model ("tourer" or a PlaneMeshes kind).
func set_kind(p_kind: String) -> void:
	kind = p_kind
	if kind == "tourer" or not PlaneMeshes.PATHS.has(kind):
		kind = "tourer"
		body.mesh = preload("res://scripts/summer_glider.gd").mesh()
	else:
		body.mesh = PlaneMeshes.mesh(kind)
		body.set_instance_shader_parameter("team", team)


## Call every frame after setting this node's basis (unscaled orientation).
func animate(b: Basis, _delta: float = 0.0, _flash: float = 0.0) -> void:
	basis = b.scaled(Vector3.ONE * SCALE)


## A point given in the touring plane's own metres, in game units (the
## frame of the plane's node: the nose towards -z).
static func local(p: Vector3) -> Vector3:
	return p * SCALE


## The wingtips (right side; the left mirrors x).
static func wingtip() -> Vector3:
	return local(Vector3(5.2, 0.22, -1.1))


## The engine's exhaust stubs either side of the nose (contrails).
static func exhausts() -> Array[Vector3]:
	return [local(Vector3(-0.62, 0.05, -3.0)), local(Vector3(0.62, 0.05, -3.0))]
