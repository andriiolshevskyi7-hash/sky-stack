extends RefCounted
## Takes the old generated ranges of Valdmark off the map (mountains stage 2):
## every height over H0 is pressed down into rolling green hills, at most
## about 700 m, so no snow, scree or cliff is left on them, and the 7.8 m
## detail (rock ribs, crags) fades out over what were their slopes. The new
## painted mountains (scripts/painted_mountains.gd) stand on this ground.
## The river, the coast, the harbour, the airfield's valley and the other
## low sites stay as they are (all below H0). Kept whole: the Citadel's rock
## (its towers stand at fixed heights, scripts/painted_sites.gd).
## Used by tools/valdmark_relief.gd at the end of every bake.

## heights below stay as they are
const H0 := 430.0
## the hills' rise: H0 + A ln(1 + (h - H0) / B): 1000 m -> ~570, 3600 m -> ~710
const A := 90.0
const B := 150.0
## the 7.8 m detail kept on the old heights (1 below DET_H0, DET_MIN over DET_H1)
const DET_H0 := 520.0
const DET_H1 := 1300.0
const DET_MIN := 0.3
## [world x, z, radius kept whole, radius of the blend]
const KEEP := [Vector4(-6400.0, -24700.0, 500.0, 1100.0)]


static func soft(h: float) -> float:
	if h <= H0:
		return h
	return H0 + A * log(1.0 + (h - H0) / B)


static func _keep(x: float, z: float) -> float:
	var k := 0.0
	for c: Vector4 in KEEP:
		var d := Vector2(x - c.x, z - c.y).length()
		k = maxf(k, 1.0 - smoothstep(c.z, c.w, d))
	return k


## hmap: the coarse heights (hn x hn over size m), det: the detail residual
## (R8, value - 128, dn x dn over dsize m). Both changed in place.
static func apply(hmap: PackedFloat32Array, hn: int, size: float, det: PackedByteArray, dn: int, dsize: float) -> void:
	var cell := size / hn
	var orig := hmap.duplicate()
	for row in hn:
		var z := (row + 0.5) * cell - size * 0.5
		for col in hn:
			var i := row * hn + col
			var h := hmap[i]
			if h <= H0:
				continue
			var x := (col + 0.5) * cell - size * 0.5
			hmap[i] = lerpf(soft(h), h, _keep(x, z))
	if det.is_empty():
		return
	# the detail: by the old height under it (nearest coarse texel; the
	# heights are smooth at that scale)
	var dt := dsize / dn
	var lut := PackedFloat32Array()
	lut.resize(hn * hn)
	for i in hn * hn:
		lut[i] = lerpf(1.0, DET_MIN, smoothstep(DET_H0, DET_H1, orig[i]))
	for row in dn:
		var z := (row + 0.5) * dt - dsize * 0.5
		var v := clampi(int((z / size + 0.5) * hn), 0, hn - 1)
		var near_keep := absf(z - KEEP[0].y) < KEEP[0].w
		for col in dn:
			var x := (col + 0.5) * dt - dsize * 0.5
			var u := clampi(int((x / size + 0.5) * hn), 0, hn - 1)
			var k := lut[v * hn + u]
			if k >= 0.999:
				continue
			if near_keep:
				k = lerpf(k, 1.0, _keep(x, z))
			var i := row * dn + col
			det[i] = clampi(roundi(128.0 + (det[i] - 128.0) * k), 0, 255)
