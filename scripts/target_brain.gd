class_name TargetBrain
extends RefCounted
## A free-flight target: no guns, no tactics. It circles gently around its
## home point at its height (classic steering), like a towed sleeve.

var jet: Jet
var state := 0
var target: Object = null
var role := -1
var _home := Vector3.ZERO
var side := 1.0


func _init(j: Jet, p_side: float) -> void:
	jet = j
	side = p_side
	j.steer_classic = true
	j.in_direct = false
	j.in_fire = false
	j.in_boost = false
	j.in_throttle = Jet.THR_MIL * 0.8


func think(_delta: float) -> void:
	# a wide circle, nudged back towards home and its height
	var to := Vector3(_home.x - jet.position.x, 0.0, _home.z - jet.position.z)
	var x := 0.3 * side
	if to.length() > 2500.0:
		var want := atan2(-to.x, -to.z)
		x = clampf(-wrapf(want - jet.yaw, -PI, PI) * 1.5, -0.6, 0.6)
	jet.in_stick = Vector2(x, clampf((_home.y - jet.position.y) * 0.004 - jet.forward3().y * 2.0, -0.5, 0.5))
	jet.in_fire = false


func aim_error() -> float:
	return 1.0
