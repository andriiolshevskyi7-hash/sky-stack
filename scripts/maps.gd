class_name Maps
## The campaign's map (MountainWorld): Valdmark, the whole theatre
## (MAP_SPEC.md). Saves keep the map id, never the index.

const LIST := [
	{
		# the campaign's one big map (docs/campaign/MAP_SPEC.md): 64 x 64 km
		# of battle area, the sea on the west, Valdmark's mountains in the
		# south, Korven's in the north, the river Siver between the plains.
		# Baked by tools/bake_valdmark.gd.
		"id": "valdmark", "kind": "valdmark", "cloud_base": 3000.0, "name": "VALDMARK", "seed": 21,
		"time": 0.315, "clouds": 0.0, "half": 32000.0, "alt": 1200.0,
		"info": "The whole theatre of war: 64 x 64 km.",
		"world": "mountains", "ceiling": 2000.0, "fog_far": 26000.0,
		"cloud_shadows": false, "painted_sky": true,
	},
]


## The map every mode flies on (menu, free flight, campaign): the whole
## theatre.
const MAIN := "valdmark"


static func by_index(i: int) -> Dictionary:
	return LIST[clampi(i, 0, LIST.size() - 1)]


static func index_of(id: String) -> int:
	for i in LIST.size():
		if LIST[i]["id"] == id:
			return i
	return 0
