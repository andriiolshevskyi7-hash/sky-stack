class_name StylePalette
## The concept palette (PROMPT_PALETTE_MOUNTAINS): five sets - dawn, day,
## dusk, overcast and night - each material's tones from dark to light,
## picked with the eyedropper from the five state concepts
## (docs/concepts/palettes_from_concepts.json: k-means clusters of the
## sky and the land of each picture). DayNight blends them by the sun and
## the weather into the 48 x 1 table the world shaders read (style_pal, see
## pixel_palette.gdshaderinc for the slots). Light and shade pick a tone
## from the set; nothing multiplies them. Display (sRGB) values.

const N := 48

## slot order (see pixel_palette.gdshaderinc):
const SNOW := 0    # D S M L
const ROCK := 4    # D S M L: cold in shade, warm in the light
const FIR := 8     # D S M L
const ICE := 12    # D S M L
const WATER := 16  # deep, body, light
const SKY := 19    # top, mid, horizon (the gradient's short form)
const FOG := 22    # the far land's haze
const MIST := 23
const CLOUD := 24  # shade, mid, lit
const SUN := 27    # then the contour, the joints, the warm accent, lamps
const SKY8 := 32   # the sky's gradient, 8 tones from the top to the horizon
const PLANE := 40  # the aircraft: shade, mid, lit, rim (lighter than the land)
const BUILD := 44  # walls: shade, mid, lit; roof snow


static func _make(d: Dictionary) -> PackedColorArray:
	var r := PackedColorArray()
	r.resize(N)
	var s8: Array = d["sky"]
	var rows := [
		[SNOW, d["snow"]], [ROCK, d["rock"]], [FIR, d["fir"]], [ICE, d["ice"]],
		[WATER, d["water"]], [SKY, [s8[1], s8[4], s8[7]]], [FOG, [d["fog"], d["mist"]]],
		[CLOUD, d["cloud"]], [SUN, [d["sun"], d["line"], d["line"], d["accent"], d["lamp"]]],
		[SKY8, s8], [PLANE, d["plane"]], [BUILD, d["build"]]]
	for row in rows:
		var list: Array = row[1]
		for i in list.size():
			r[int(row[0]) + i] = Color.html(list[i])
	return r


## 1. Dawn (the airfield, zone_01 at sunrise): white light with a little
## warm yellow, a peach horizon by the sun
static func dawn() -> PackedColorArray:
	return _make({
		"snow": ["#6473ab", "#7785bf", "#a6a9d7", "#f1dee0"],
		"rock": ["#3e4762", "#4f546e", "#786d7e", "#a68f91"],
		"fir": ["#1c202a", "#292f41", "#323c53", "#3e4762"],
		"ice": ["#5a6087", "#7785bf", "#8d98d1", "#cac0d7"],
		"water": ["#292f41", "#3e4762", "#7f85ba"],
		"sky": ["#353e5d", "#4e5984", "#646fa1", "#7f85ba", "#999cce", "#bba2b9", "#ebc0af", "#f3dad1"],
		"fog": "#a6a9d7", "mist": "#cac0d7",
		"cloud": ["#646fa1", "#bba2b9", "#ebc0af"],
		"sun": "#f3dad1", "line": "#1c202a", "accent": "#ebc0af", "lamp": "#f1dee0",
		"plane": ["#5a6087", "#8d98d1", "#cac0d7", "#f1dee0"],
		"build": ["#3e4762", "#5a6087", "#786d7e", "#cac0d7"],
	})


## 2. Day (the capital): plain white light, the snow a little blue
static func day() -> PackedColorArray:
	return _make({
		"snow": ["#6271a4", "#7585c3", "#adb5e0", "#ebe4ef"],
		"rock": ["#3b405d", "#484e70", "#776774", "#8e8599"],
		"fir": ["#1d202b", "#2d3246", "#3b405d", "#484e70"],
		"ice": ["#6271a4", "#7585c3", "#919cce", "#c2c7e9"],
		"water": ["#2d3246", "#3b405d", "#7286bc"],
		"sky": ["#576ea1", "#6479ae", "#7286bc", "#889bce", "#9caad9", "#aab4df", "#b8bee5", "#d6d5ec"],
		"fog": "#b8bee5", "mist": "#c2c7e9",
		"cloud": ["#7286bc", "#adb5e0", "#ebe4ef"],
		"sun": "#f4f2f6", "line": "#1d202b", "accent": "#c0acae", "lamp": "#ebe4ef",
		"plane": ["#535e88", "#919cce", "#c2c7e9", "#ebe4ef"],
		"build": ["#3b405d", "#535e88", "#776774", "#c2c7e9"],
	})


## 3. Dusk (the citadel): pink-violet, warm, peach by the sun
static func dusk() -> PackedColorArray:
	return _make({
		"snow": ["#6e79c4", "#8c85ad", "#c4bee1", "#ebe0e4"],
		"rock": ["#3c4063", "#514e70", "#716e9a", "#9f7579"],
		"fir": ["#151725", "#202640", "#2d3252", "#3c4063"],
		"ice": ["#6e79c4", "#8c85ad", "#9197d8", "#c4bee1"],
		"water": ["#202640", "#2d3252", "#6e6ca0"],
		"sky": ["#1d1f35", "#343758", "#585482", "#6e6ca0", "#8a87be", "#a2728d", "#ec9c84", "#ec9c84"],
		"fog": "#8c85ad", "mist": "#c4bee1",
		"cloud": ["#343758", "#585482", "#ec9c84"],
		"sun": "#d8d2e1", "line": "#151725", "accent": "#dfa590", "lamp": "#dfa590",
		"plane": ["#514e70", "#8c85ad", "#c4bee1", "#dfa590"],
		"build": ["#2d3252", "#514e70", "#716e9a", "#c4bee1"],
	})


## 4. Overcast (the port): darker, no bright light, cold, less contrast
static func overcast() -> PackedColorArray:
	return _make({
		"snow": ["#5a689b", "#7b87b9", "#acb5e1", "#e2e3f3"],
		"rock": ["#232c45", "#4f5d86", "#776d7d", "#af9e9e"],
		"fir": ["#121620", "#1c2540", "#303c5a", "#3b4a70"],
		"ice": ["#6371a3", "#7b87b9", "#939fd6", "#cecfec"],
		"water": ["#1a1d29", "#232e48", "#3b4a70"],
		"sky": ["#333e61", "#47547f", "#576491", "#6774a4", "#7885b6", "#8b96c7", "#9da9de", "#bcc4ed"],
		"fog": "#8b96c7", "mist": "#acb5e1",
		"cloud": ["#333e61", "#576491", "#8b96c7"],
		"sun": "#bcc4ed", "line": "#1a1d29", "accent": "#af9e9e", "lamp": "#e9e7f3",
		"plane": ["#4f5d86", "#7b87b9", "#acb5e1", "#e9e7f3"],
		"build": ["#303c5a", "#4f5d86", "#776d7d", "#acb5e1"],
	})


## 5. Night (the enemy plain): deep blue, warm lights
static func night() -> PackedColorArray:
	return _make({
		"snow": ["#2a3866", "#3e4d8a", "#5262a7", "#8a95cf"],
		"rock": ["#141a2e", "#24294a", "#4b3c4c", "#7b6e91"],
		"fir": ["#0a0e1a", "#141a2e", "#1c223c", "#2a3055"],
		"ice": ["#2a3866", "#3e4d8a", "#5262a7", "#8a95cf"],
		"water": ["#0f1423", "#1c223c", "#37487a"],
		"sky": ["#182545", "#1c2a4e", "#202f58", "#253463", "#2a3a69", "#30416f", "#37487a", "#4b5e96"],
		"fog": "#37487a", "mist": "#44518e",
		"cloud": ["#1c223c", "#2a3a69", "#697db9"],
		"sun": "#bbc2dd", "line": "#0f1423", "accent": "#7b6e91", "lamp": "#e4b594",
		"plane": ["#364072", "#5262a7", "#969fd3", "#ece3d8"],
		"build": ["#1c223c", "#2a3055", "#44518e", "#6474bd"],
	})


static func _mix(a: PackedColorArray, b: PackedColorArray, k: float) -> PackedColorArray:
	if k <= 0.0:
		return a
	if k >= 1.0:
		return b
	var r := PackedColorArray()
	r.resize(N)
	for i in N:
		r[i] = a[i].lerp(b[i], k)
	return r


## (overcast and night: their darkest and lightest tones pushed out to the
## concepts' range, which the haze and the pixel average narrowed)
## The blend for a sun elevation (sin), night amount and overcast; morning:
## the sun is rising (dawn's set, else dusk's).
static func blend(e: float, night_k: float, overcast_k: float, morning := false) -> PackedColorArray:
	if _sets.is_empty():
		_sets = {"dawn": dawn(), "day": day(), "dusk": dusk(), "overcast": overcast(), "night": night()}
	var low_k := clampf(1.0 - (absf(e) - 0.1) / 0.22, 0.0, 1.0) * (1.0 - night_k)
	var p := _mix(_sets["day"], _sets["dawn"] if morning else _sets["dusk"], low_k)
	p = _mix(p, _sets["overcast"], overcast_k * (1.0 - night_k))
	return _mix(p, _sets["night"], night_k)


static var _sets := {}
