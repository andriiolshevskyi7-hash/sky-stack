extends SceneTree
## Finds flat dry land on the Valdmark map, far from the named places.
func _init() -> void:
	var img: Image = load("res://scripts/../assets/terrain/valdmark_height.res")
	var cpu := img.duplicate() as Image
	cpu.convert(Image.FORMAT_RF)
	var h := cpu.get_data().to_float32_array()
	var n := cpu.get_width()
	var size := 80000.0
	var pts: Array[Vector2] = []
	for item in MapGrid.points():
		pts.append(MapGrid.to_world(item.grid, 32000.0))
	var res := []
	var step := 1000.0
	var x := -28000.0
	while x <= 28000.0:
		var z := -28000.0
		while z <= 28000.0:
			var near := 1e9
			for p in pts:
				near = minf(near, p.distance_to(Vector2(x, z)))
			if near > 5000.0:
				var s := 0.0
				var s2 := 0.0
				var lo := 1e9
				var hi := -1e9
				var c := 0
				for dz in range(-4000, 4001, 250):
					for dx in range(-4000, 4001, 250):
						var u := clampi(int(((x + dx) / size + 0.5) * n), 0, n - 1)
						var v := clampi(int(((z + dz) / size + 0.5) * n), 0, n - 1)
						var y := h[v * n + u]
						s += y; s2 += y * y; c += 1
						lo = minf(lo, y); hi = maxf(hi, y)
				var m := s / c
				if lo > 75.0:
					res.append([hi - lo, x, z, m, near])
			z += step
		x += step
	res.sort_custom(func(a, b): return a[0] < b[0])
	for i in mini(15, res.size()):
		print("range %.0f  x %.0f z %.0f mean %.0f near %.0f" % res[i])
	quit()
