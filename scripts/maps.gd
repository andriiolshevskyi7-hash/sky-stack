class_name Maps
## The campaign's maps (MountainWorld): the winter front, the frozen
## coast and Valdmark (the whole theatre, MAP_SPEC.md). Saves keep the map id, never the index.

enum { FEAT_NONE, FEAT_MESA, FEAT_PEAK }

const LIST := [
	{
		# painted pixel-art look: snowy ridges around a river valley, propeller
		# fighters (MountainWorld + VoxelModel), lower render resolution with
		# an ordered-dither tone pass
		"id": "winter", "cloud_base": 3000.0, "name": "WINTER FRONT", "seed": 3, "land": 0.0, "feature": FEAT_NONE,
		"city": 0.0, "towns": 0.0, "time": 0.315, "clouds": 0.0, "half": 12000.0, "alt": 3900.0,
		"carriers": false, "info": "Snowy peaks, a river valley, propeller fighters.",
		"world": "mountains", "pixel_h": 450, "ceiling": 6500.0, "fog_far": 15000.0,
		"pal": {"deepest": Color(0.07, 0.30, 0.66), "deep": Color(0.12, 0.45, 0.85), "shallow": Color(0.25, 0.78, 0.92),
			"sand": Color(0.86, 0.90, 0.95), "sand_wet": Color(0.74, 0.80, 0.88), "grass": Color(0.93, 0.95, 0.98),
			"grass_light": Color(0.98, 0.99, 1.0), "forest": Color(0.26, 0.42, 0.34), "frozen": false},
		"landmarks": [],
	},
	{
		# the winter front's mountains and river valley, with the open sea
		# along the left 30% of the battle area (ships come later)
		"id": "coast", "cloud_base": 3000.0, "name": "FROZEN COAST", "seed": 11, "land": 0.0, "feature": FEAT_NONE,
		"city": 0.0, "towns": 0.0, "time": 0.315, "clouds": 0.0, "half": 12000.0, "alt": 3900.0,
		"carriers": false, "info": "Snowy peaks running down to a cold sea.",
		"world": "mountains", "coast_x": -4800.0, "pixel_h": 450, "ceiling": 6500.0, "fog_far": 15000.0,
		"pal": {"deepest": Color(0.07, 0.30, 0.66), "deep": Color(0.12, 0.45, 0.85), "shallow": Color(0.25, 0.78, 0.92),
			"sand": Color(0.86, 0.90, 0.95), "sand_wet": Color(0.74, 0.80, 0.88), "grass": Color(0.93, 0.95, 0.98),
			"grass_light": Color(0.98, 0.99, 1.0), "forest": Color(0.26, 0.42, 0.34), "frozen": false},
		"landmarks": [],
	},
	{
		# the campaign's one big map (docs/campaign/MAP_SPEC.md): 64 x 64 km
		# of battle area, the sea on the west, Valdmark's mountains in the
		# south, Korven's in the north, the river Siver between the plains.
		# Baked by tools/bake_valdmark.gd. The missions move here at stage 3.
		"id": "valdmark", "kind": "valdmark", "cloud_base": 3000.0, "name": "VALDMARK", "seed": 21, "land": 0.0, "feature": FEAT_NONE,
		"city": 0.0, "towns": 0.0, "time": 0.315, "clouds": 0.0, "half": 32000.0, "alt": 3400.0,
		"carriers": false, "info": "The whole theatre of war: 64 x 64 km.",
		"world": "mountains", "pixel_h": 450, "ceiling": 6500.0, "fog_far": 15000.0,
		# the pixel-art style (PROMPT_MAP_STYLE): crisp edges (no MSAA, 2x if
		# the ridges crawl), no dithered tone pass, no cloud shadows for now
		"msaa": 0, "tone_dither": 0.0, "cloud_shadows": false, "pixel_sky": true, "tone_levels": 48.0,
		"pal": {"deepest": Color(0.07, 0.30, 0.66), "deep": Color(0.12, 0.45, 0.85), "shallow": Color(0.25, 0.78, 0.92),
			"sand": Color(0.86, 0.90, 0.95), "sand_wet": Color(0.74, 0.80, 0.88), "grass": Color(0.93, 0.95, 0.98),
			"grass_light": Color(0.98, 0.99, 1.0), "forest": Color(0.26, 0.42, 0.34), "frozen": false},
		"landmarks": [],
	},
]


## The map every mode flies on (menu, free flight, campaign): the whole
## theatre. The missions still name their old small map ("winter",
## "coast") until stage 3 moves their places onto Valdmark; they fly here
## already.
const MAIN := "valdmark"


static func by_index(i: int) -> Dictionary:
	return LIST[clampi(i, 0, LIST.size() - 1)]


static func index_of(id: String) -> int:
	for i in LIST.size():
		if LIST[i]["id"] == id:
			return i
	return 0
