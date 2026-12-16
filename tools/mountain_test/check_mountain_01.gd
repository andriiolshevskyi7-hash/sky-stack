extends SceneTree
## mountain_01's collision: MountainWorld.height() across the mountain
## (the jet crashes below height() + its clearance) against the bare ground.
func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var mw := MountainWorld.new()
	root.add_child(mw)
	mw.build(0, -1e9, "valdmark")
	var m = mw.mountain01
	print("mountain01: ", m != null, " foot %.1f base %.1f LOD tris %s" % [m.foot, m.base_y, m.triangles()])
	var best := Vector3.ZERO
	for i in range(-40, 41):
		var l := Vector2(i * 70.0, 0.0)
		var w: Vector2 = m.to_world2(l)
		var h: float = mw.height(w.x, w.y)
		var g: float = mw._terrain_height(w.x, w.y)
		if i % 5 == 0:
			print("local x %6.0f  ground %6.1f  height() %7.1f" % [l.x, g, h])
		if h > best.y:
			best = Vector3(w.x, h, w.y)
	var peak := Vector3.ZERO
	for zi in range(-30, 31):
		for xi in range(-40, 41):
			var w: Vector2 = m.to_world2(Vector2(xi * 70.0, zi * 70.0))
			var h: float = mw.height(w.x, w.y)
			if h > peak.y:
				peak = Vector3(w.x, h, w.y)
	print("summit (collision) %s, above the foot %.0f m" % [peak, peak.y - m.foot])
	quit()
