class_name MapGrid
## The MAP_SPEC grid (docs/campaign/MAP_SPEC.md): x 0..100 from west to
## east, y 0..100 from north to south, over the battle area (WorldMap.half
## each way from the centre). World x grows east, world z grows south, so
## grid x -> world x and grid y -> world z. The key points live in
## campaign/map_points.json.

const POINTS_PATH := "res://campaign/map_points.json"

static var _points: Array = []


## World (x, z) of a grid point on a battle area of half size `half`.
static func to_world(g: Vector2, half: float) -> Vector2:
	return Vector2(-half + g.x / 100.0 * half * 2.0, -half + g.y / 100.0 * half * 2.0)


## Grid point of a world (x, z).
static func to_grid(x: float, z: float, half: float) -> Vector2:
	return Vector2((x + half) / (half * 2.0) * 100.0, (z + half) / (half * 2.0) * 100.0)


## The key points: [{id, num, name, grid: Vector2, pic: Vector2, missions}].
static func points() -> Array:
	if not _points.is_empty():
		return _points
	var data = JSON.parse_string(FileAccess.get_file_as_string(POINTS_PATH))
	if data is Dictionary:
		for p: Dictionary in data.get("points", []):
			var q := p.duplicate()
			q["grid"] = Vector2(p["grid"][0], p["grid"][1])
			q["pic"] = Vector2(p["pic"][0], p["pic"][1])
			_points.append(q)
	return _points
