class_name StylePalette
## The concept palette (PROMPT_ART_DIRECTION): every material's tones from
## dark to light, picked from the seven zone concepts (docs/concepts/zones)
## by clustering their colours (k-means, 24 day colours from zones 1-4 and 7,
## 16 overcast ones from zone 6, 12 night ones from zone 5). A set each for
## day, overcast, dusk and night; DayNight blends them by the sun and the
## weather into the 32 x 1 table the world shaders read (style_pal, see
## pixel_palette.gdshaderinc for the slots). Display (sRGB) values.

const N := 32

static func _c(r: float, g: float, b: float) -> Color:
	return Color(r, g, b)

## slot order: snow D S M L, rock D S M L, fir D S M L, ice D S M L,
## water deep / body / light, sky top / mid / horizon, far haze, mist,
## cloud shade / mid / lit, sun, contour, joints, (2 spare)
static func day() -> PackedColorArray:
	return PackedColorArray([
		_c(0.35, 0.39, 0.59), _c(0.45, 0.50, 0.73), _c(0.60, 0.63, 0.84), _c(0.73, 0.75, 0.91),
		_c(0.11, 0.12, 0.17), _c(0.19, 0.20, 0.29), _c(0.28, 0.29, 0.39), _c(0.39, 0.39, 0.49),
		_c(0.09, 0.10, 0.15), _c(0.13, 0.15, 0.21), _c(0.20, 0.24, 0.32), _c(0.29, 0.35, 0.44),
		_c(0.40, 0.46, 0.68), _c(0.52, 0.57, 0.78), _c(0.64, 0.67, 0.86), _c(0.74, 0.76, 0.91),
		_c(0.13, 0.20, 0.33), _c(0.22, 0.31, 0.47), _c(0.48, 0.52, 0.73),
		_c(0.50, 0.54, 0.73), _c(0.60, 0.62, 0.80), _c(0.72, 0.72, 0.86),
		_c(0.56, 0.59, 0.77), _c(0.66, 0.68, 0.85),
		_c(0.52, 0.53, 0.70), _c(0.66, 0.66, 0.81), _c(0.84, 0.83, 0.91),
		_c(0.95, 0.93, 0.90), _c(0.10, 0.11, 0.18), _c(0.11, 0.11, 0.17),
		_c(0, 0, 0), _c(0, 0, 0)])


## zone_06: dark grey-blue sky, the whole picture darker, little contrast
static func overcast() -> PackedColorArray:
	return PackedColorArray([
		_c(0.30, 0.35, 0.52), _c(0.40, 0.46, 0.66), _c(0.54, 0.60, 0.80), _c(0.70, 0.74, 0.89),
		_c(0.11, 0.13, 0.19), _c(0.20, 0.22, 0.32), _c(0.30, 0.31, 0.39), _c(0.40, 0.39, 0.46),
		_c(0.07, 0.09, 0.14), _c(0.10, 0.13, 0.19), _c(0.17, 0.21, 0.30), _c(0.24, 0.29, 0.40),
		_c(0.34, 0.40, 0.60), _c(0.44, 0.50, 0.70), _c(0.56, 0.61, 0.80), _c(0.66, 0.70, 0.86),
		_c(0.12, 0.17, 0.27), _c(0.20, 0.26, 0.39), _c(0.40, 0.46, 0.63),
		_c(0.25, 0.29, 0.42), _c(0.38, 0.43, 0.60), _c(0.60, 0.65, 0.82),
		_c(0.45, 0.51, 0.69), _c(0.62, 0.67, 0.84),
		_c(0.22, 0.25, 0.36), _c(0.34, 0.38, 0.52), _c(0.50, 0.55, 0.71),
		_c(0.70, 0.73, 0.85), _c(0.08, 0.09, 0.15), _c(0.09, 0.10, 0.15),
		_c(0, 0, 0), _c(0, 0, 0)])


## zones 1 and 4 at sunset: lavender light, a peach horizon, violet shade
static func dusk() -> PackedColorArray:
	return PackedColorArray([
		_c(0.33, 0.35, 0.55), _c(0.43, 0.47, 0.70), _c(0.62, 0.62, 0.82), _c(0.82, 0.76, 0.86),
		_c(0.12, 0.13, 0.19), _c(0.21, 0.21, 0.30), _c(0.33, 0.30, 0.40), _c(0.50, 0.42, 0.48),
		_c(0.08, 0.09, 0.14), _c(0.12, 0.14, 0.20), _c(0.19, 0.22, 0.31), _c(0.28, 0.31, 0.40),
		_c(0.38, 0.43, 0.64), _c(0.50, 0.54, 0.75), _c(0.65, 0.67, 0.85), _c(0.86, 0.80, 0.86),
		_c(0.13, 0.20, 0.33), _c(0.22, 0.29, 0.45), _c(0.80, 0.70, 0.74),
		_c(0.42, 0.42, 0.62), _c(0.62, 0.58, 0.74), _c(0.90, 0.74, 0.68),
		_c(0.55, 0.53, 0.70), _c(0.66, 0.62, 0.78),
		_c(0.45, 0.42, 0.58), _c(0.66, 0.58, 0.70), _c(0.92, 0.76, 0.68),
		_c(1.00, 0.88, 0.70), _c(0.10, 0.10, 0.17), _c(0.11, 0.10, 0.16),
		_c(0, 0, 0), _c(0, 0, 0)])


## zone_05: a deep blue night in which the relief still reads
static func night() -> PackedColorArray:
	return PackedColorArray([
		_c(0.13, 0.17, 0.30), _c(0.20, 0.25, 0.45), _c(0.29, 0.35, 0.60), _c(0.40, 0.46, 0.73),
		_c(0.06, 0.07, 0.11), _c(0.10, 0.12, 0.20), _c(0.18, 0.19, 0.28), _c(0.28, 0.26, 0.33),
		_c(0.05, 0.06, 0.10), _c(0.08, 0.10, 0.16), _c(0.11, 0.14, 0.23), _c(0.15, 0.19, 0.30),
		_c(0.16, 0.21, 0.37), _c(0.22, 0.28, 0.48), _c(0.30, 0.37, 0.62), _c(0.40, 0.46, 0.72),
		_c(0.06, 0.08, 0.15), _c(0.10, 0.14, 0.25), _c(0.26, 0.32, 0.54),
		_c(0.05, 0.07, 0.13), _c(0.10, 0.13, 0.24), _c(0.20, 0.25, 0.42),
		_c(0.16, 0.20, 0.35), _c(0.22, 0.27, 0.45),
		_c(0.09, 0.11, 0.19), _c(0.14, 0.17, 0.29), _c(0.24, 0.28, 0.45),
		_c(0.90, 0.92, 1.00), _c(0.04, 0.05, 0.09), _c(0.05, 0.05, 0.09),
		_c(0, 0, 0), _c(0, 0, 0)])


static func _mix(a: PackedColorArray, b: PackedColorArray, k: float) -> PackedColorArray:
	if k <= 0.0:
		return a
	var r := PackedColorArray()
	r.resize(N)
	for i in N:
		r[i] = a[i].lerp(b[i], k)
	return r


## The blend for a sun elevation (sin), night amount and overcast.
static func blend(e: float, night_k: float, overcast_k: float) -> PackedColorArray:
	var dusk_k := clampf(1.0 - absf(e) / 0.3, 0.0, 1.0) * (1.0 - night_k)
	var p := _mix(day(), dusk(), dusk_k)
	p = _mix(p, overcast(), overcast_k * (1.0 - night_k))
	return _mix(p, night(), night_k)
