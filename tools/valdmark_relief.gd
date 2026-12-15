extends MountainWorld
## Offline only. Start from the generator's uncut heights on every bake.
func shape_relief(coarse: Image, detail: PackedByteArray) -> Array[Image]:
	valdmark = true
	size = VALDMARK_SIZE
	hn = VALDMARK_HN
	# Match the half precision of the original source before carving.
	coarse.convert(Image.FORMAT_RH)
	coarse.convert(Image.FORMAT_RF)
	hmap = coarse.get_data().to_float32_array()
	det = detail
	_carve_siver()
	_shape_harbour()
	_shape_siver_banks()
	_siver_boulders()
	_harbour_ledge()
	var result := Image.create_from_data(hn, hn, false, Image.FORMAT_RF, hmap.to_byte_array())
	result.convert(Image.FORMAT_RH)
	return [result, Image.create_from_data(DETAIL_N, DETAIL_N, false, Image.FORMAT_R8, det)]


# The village stands on a low terrace above the docks. Preserve the
# channel and the eastern edge of the quay when shaping the headlands.
func _shape_harbour() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 3458
	noise.frequency = 0.003
	var cell := size / hn
	var centre := Vector2i((Harbour.ORIGIN.x / size + 0.5) * hn, (Harbour.ORIGIN.z / size + 0.5) * hn)
	for row in range(centre.y - 143, centre.y + 32):
		var z := (row + 0.5) * cell - size * 0.5 - Harbour.ORIGIN.z
		for col in range(centre.x, centre.x + 137):
			var x := (col + 0.5) * cell - size * 0.5 - Harbour.ORIGIN.x
			var i := row * hn + col
			var grain := noise.get_noise_2d(x, z)
			var jag := noise.get_noise_2d(x * 4.0, z * 4.0)
			if z > 330.0 and x < 640.0:
				var lip := z - 382.0 + 0.12 * x + 24.0 * grain + 13.0 * jag
				var cape := smoothstep(0.0, 35.0, lip) * smoothstep(38.0, 111.0, x + 36.0 * grain)
				var shelf := 115.0 + grain * 19.0 + jag * 9.0
				hmap[i] = lerpf(hmap[i], maxf(hmap[i], shelf), cape * (1.0 - smoothstep(537.0, 640.0, x)) * (1.0 - smoothstep(589.0, 790.0, z)))
			if z > 810.0 or x < 320.0:
				continue
			var rim := smoothstep(520.0, 698.0, x + 75.0 * grain + jag * 28.0)
			var bench := 165.0 + 14.0 * grain + 5.0 * jag
			var summit := absf(z + 2380.0 + 312.0 * sin(x / 463.0) + 243.0 * grain)
			var spine := maxf(0.0, 1.0 - summit / 1560.0)
			var peak := spine * (438.0 + 248.0 * grain + 82.0 * jag) * smoothstep(775.0, 2080.0, x)
			var spur := absf(z + 1470.0 + 270.0 * sin(x / 321.0) + 188.0 * grain)
			peak += maxf(0.0, 1.0 - spur / 940.0) * (373.0 + 145.0 * grain) * smoothstep(1390.0, 2550.0, x)
			# A second, offset shoulder above the industrial end of the bay.
			var shoulder := absf(z + 312.0 + 265.0 * grain + sin(x / 190.0) * 124.0)
			peak += maxf(0.0, 1.0 - shoulder / 1420.0) * (435.0 + 185.0 * grain) * smoothstep(1250.0, 2650.0, x)
			var blend := rim * maxf(smoothstep(500.0, 665.0, -z), smoothstep(1020.0, 1650.0, x) * (1.0 - smoothstep(150.0, 785.0, z))) * (1.0 - smoothstep(3210.0, 4120.0, x)) * (1.0 - smoothstep(3450.0, 4330.0, -z))
			hmap[i] = lerpf(hmap[i], maxf(hmap[i], bench + peak), blend)
			hmap[i] = lerpf(hmap[i], Harbour.terrace(x), Harbour.terrace_weight(x,z))
			hmap[i] = lerpf(hmap[i], Rail.elevation(z), Rail.weight(x,z))


# Shape the exposed face at detail-map resolution. The upper terrace
# starts west of the first houses and the channel stays clear of the pier.
func _harbour_ledge() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 875
	noise.frequency = 0.006
	var origin := Vector2(Harbour.ORIGIN.x, Harbour.ORIGIN.z)
	var mid := Vector2i((origin + Vector2.ONE * DETAIL_SIZE * 0.5) / DETAIL_T)
	for row in range(mid.y-276, mid.y-62):
		var z := (row+0.5)*DETAIL_T - DETAIL_SIZE*0.5
		var along := origin.y-z
		var fade := smoothstep(590.0, 765.0, along) * (1.0-smoothstep(1640.0,2100.0,along))
		var inlet := noise.get_noise_1d(along)
		var rib := noise.get_noise_1d(along*5.0)
		var rim := 632.0 + 92.0*inlet + 23.0*rib
		for col in range(mid.x+54, mid.x+188):
			var x := (col+0.5)*DETAIL_T - DETAIL_SIZE*0.5
			var grade := Harbour.terrace_weight(x-origin.x, z-origin.y)
			grade = maxf(grade, Rail.weight(x-origin.x,z-origin.y))
			if grade > 0.0:
				var index := row*DETAIL_N+col
				det[index] = roundi(lerpf(det[index], 128.0, grade))
			var d := x-origin.x-rim
			var weight := (1.0-grade) * fade * (1.0-smoothstep(48.0,116.0,absf(d)))
			if weight <= 0.0:
				continue
			var rough := noise.get_noise_2d(x*4.0,z*4.0)
			var gully := smoothstep(0.13,0.52,inlet)
			var face := smoothstep(-21.0 + rough*9.0 - 40.0*gully, 26.0 + rough*18.0 + 44.0*gully, d)
			var crest := 162.0 + 13.0*rib + 9.0*rough - 31.0*gully
			var target := lerpf(39.0, crest, face)
			var i := row*DETAIL_N+col
			var old := _terrain_height(x,z)
			det[i] = clampi(det[i] + roundi((target-old)*weight),0,255)


func _carve_siver() -> void:
	var step := size / hn
	for col in hn:
		var x := (col + 0.5) * step - size * 0.5
		var drop := WATER_Y - water_level(x)
		if drop == 0.0:
			continue
		for row in range(hn / 2 - 180, hn / 2 + 180):
			var i := row * hn + col
			# Keep the submerged profile and cut a narrow face below the snow.
			hmap[i] -= drop * (1.0 - smoothstep(WATER_Y, WATER_Y + 6.0, hmap[i]))


# Follow the wet interval in each column, including the bends between
# crossings. Write the same 7.8 m relief for terrain, trees and collisions.
func _shape_siver_banks() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 713
	noise.frequency = 0.008
	var origins := [640.0, 1280.0, 0.0]
	for k in SIVER_CROSSINGS.size():
		var cx: float = SIVER_CROSSINGS[k]
		var mid := roundi((cx + DETAIL_SIZE * 0.5) / DETAIL_T)
		# (a deep crossing shapes its gorge as far as the water stays low)
		var half := 430 if float(SIVER_DROPS[k]) > 30.0 else 200
		for col in range(mid - half, mid + half):
			var x := (col + 0.5) * DETAIL_T - DETAIL_SIZE * 0.5
			var dx := x - cx
			var level := water_level(x)
			var wet := false
			for j in range(-12, 13):
				var z := float(origins[k]) + j * 125.0
				var y := height(x, z)
				if j > -12 and wet != (y <= level):
					var side := 1.0 if wet else -1.0
					var edge := z if not wet else z - 125.0
					# Bisect from the last wet sample to the dry one.
					var interval := 125.0
					for n in 6:
						interval *= 0.5
						if height(x, edge + side * interval) <= level:
							edge += side * interval
					_siver_profile(col, x, edge, side, dx, level, noise)
				wet = y <= level


func _siver_profile(col: int, x: float, edge: float, side: float, dx: float,
		level: float, noise: FastNoiseLite) -> void:
	var reach := absf(dx)
	var rough := noise.get_noise_2d(x, edge)
	var spur := noise.get_noise_2d(x * 3.8, edge * 0.5)
	# A deep crossing: the river runs in a gorge between rock walls, with
	# a narrow shelf of rock at the water and two or three ledges up the
	# wall (STYLE_BIBLE 6; the reference: a mountain river under an arch).
	var gorge := smoothstep(30.0, 42.0, WATER_Y - level)
	var weight := maxf(1.0 - smoothstep(980.0, 1500.0, reach), gorge)
	var cliff := maxf(maxf(1.0 - smoothstep(175.0, 345.0, reach),
		smoothstep(-0.15, 0.32, rough + 0.18 * spur)), gorge)
	var ledge_n := 3.0 if spur > 0.05 else 2.0
	var shelf := 4.0 + 5.0 * (0.5 + 0.5 * rough)
	var wall_w := 34.0 + 16.0 * rough + 8.0 * spur
	var start := roundi((edge + DETAIL_SIZE * 0.5) / DETAIL_T - 0.5)
	for j in range(1, 25):
		var row := start + j * int(side)
		var z := (row + 0.5) * DETAIL_T - DETAIL_SIZE * 0.5
		var d := (z - edge) * side
		var old := height(x, z)
		var influence := weight * (1.0 - smoothstep(112.0, 182.0, d))
		var ramp := smoothstep(-8.0, 144.0 + rough * 40.0, d)
		var wall := smoothstep(5.0 + spur * 7.0, 31.0 + spur * 13.0, d)
		var crest := SIVER_CREST + cliff * (5.0 * rough + 6.0 * spur) * smoothstep(40.0, 145.0, reach)
		var target := lerpf(level, crest, lerpf(ramp, wall, cliff))
		if gorge > 0.0:
			# steep risers between flat ledges, the lowest a rock shelf a
			# couple of metres above the water
			var t := clampf((d - shelf) / wall_w, 0.0, 1.0) * ledge_n
			var step_k := (floorf(t) + smoothstep(0.2, 0.7, fposmod(t, 1.0))) / ledge_n
			if t >= ledge_n:
				step_k = 1.0
			var drop_k := 0.05 if d > 0.0 else 0.0
			var cut := lerpf(level, crest, maxf(drop_k, step_k))
			target = lerpf(target, cut, gorge)
		var i := row * DETAIL_N + col
		det[i] = clampi(det[i] + roundi((target - old) * influence), 0, 255)


# Boulders in the bed of a deep crossing's gorge: rounded blocks, a few
# metres above the water or just under it, many along the banks and on the
# rapids where the water falls, few in the deep middle. In the detail map,
# so the water foams round them and they collide.
func _siver_boulders() -> void:
	var cells := FastNoiseLite.new()
	cells.noise_type = FastNoiseLite.TYPE_CELLULAR
	cells.seed = 4117
	cells.frequency = 1.0 / 34.0
	cells.cellular_jitter = 0.9
	cells.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
	var vals := cells.duplicate() as FastNoiseLite
	vals.cellular_return_type = FastNoiseLite.RETURN_CELL_VALUE
	var origins := [640.0, 1280.0, 0.0]
	for k in SIVER_CROSSINGS.size():
		if float(SIVER_DROPS[k]) <= 30.0:
			continue
		var cx: float = SIVER_CROSSINGS[k]
		var mid := Vector2i(roundi((cx + DETAIL_SIZE * 0.5) / DETAIL_T), roundi((float(origins[k]) + DETAIL_SIZE * 0.5) / DETAIL_T))
		var new_h := {}
		for col in range(mid.x - 430, mid.x + 430):
			var x := (col + 0.5) * DETAIL_T - DETAIL_SIZE * 0.5
			var level := water_level(x)
			var deep := smoothstep(20.0, 36.0, WATER_Y - level)
			if deep <= 0.0:
				continue
			# the rapids: where the water surface falls
			var fall := absf(water_level(x + 40.0) - water_level(x - 40.0)) / 80.0
			var rapid := smoothstep(0.004, 0.018, fall)
			for row in range(mid.y - 200, mid.y + 200):
				var z := (row + 0.5) * DETAIL_T - DETAIL_SIZE * 0.5
				var old := _terrain_height(x, z)
				var depth := level - old
				if depth < 0.5:
					continue
				var v := vals.get_noise_2d(x, z)
				# (along the banks and on the rapids most cells hold a boulder)
				var need := lerpf(0.15, 0.82, smoothstep(2.0, 9.0, depth)) - 0.45 * rapid
				if v < need:
					continue
				var dist := cells.get_noise_2d(x, z) + 1.0
				var r := 0.42 + 0.22 * fposmod(v * 7.31, 1.0)
				if dist >= r:
					continue
				var top := level + lerpf(-1.5, 4.5, fposmod(v * 13.7, 1.0)) * deep
				var size := 9.0 + 9.0 * fposmod(v * 3.9, 1.0)
				var dome := top - size * (1.0 - sqrt(maxf(0.0, 1.0 - (dist / r) * (dist / r))))
				if dome > old:
					new_h[row * DETAIL_N + col] = roundi(dome - old)
		for i: int in new_h:
			det[i] = clampi(det[i] + int(new_h[i]), 0, 255)
