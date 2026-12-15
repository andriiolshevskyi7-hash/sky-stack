class_name PlaneModel
extends Node3D
## The aircraft every plane flies for now: the little red touring plane
## (SummerGlider's rounded mesh). More types come later as models of their
## own. Scaled to the game's plane size (GAME_LEN metres nose to tail).

const GAME_LEN := 40.0
const SCALE := GAME_LEN / 9.3
## Wingspan in game metres (the mesh's tips at x = +-5.22).
const SPAN := 10.44 * SCALE

var body: MeshInstance3D
## The parked planes' landing gear (Airfield), shown on the ground.
var gear: MeshInstance3D
var team := 0


func setup(p_team: int = 0) -> PlaneModel:
	team = p_team
	body = MeshInstance3D.new()
	body.name = "Body"
	body.mesh = preload("res://scripts/summer_glider.gd").mesh()
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(body)
	return self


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
