class_name WorldMap
extends Node3D
## Applies a campaign map from Maps.LIST (the MountainWorld maps): terrain
## palette, clouds, time of day, battle-area boundary; the game switches its
## art style to the mountains (Main.set_world_style).

var index := -1
var def: Dictionary = {}
var half := 12000.0 # battle area half size (world units)
var game: Node

const BORDER_WARN := 350.0 # warning starts this far inside the edge


func current() -> Dictionary:
	return def if not def.is_empty() else Maps.by_index(0)


## Switch maps (no-op if already active unless force).
func apply(i: int, force: bool = false) -> void:
	i = clampi(i, 0, Maps.LIST.size() - 1)
	if i == index and not force:
		return
	index = i
	def = Maps.by_index(i)
	# the old island generator under the chunk streamer: no land, no city
	CityGen.feature = CityGen.FEAT_NONE
	CityGen.city_scale = 0.0
	CityGen.town_scale = 0.0
	CityGen.neon = false
	CityGen.clear_spots = []
	half = float(def["half"])
	Stacks.rebuild_islands(int(def["seed"]), 0.0)
	_apply_palette()
	if game != null and game.daynight != null:
		game.daynight.beam_count = 3
	if game != null and game.has_method("set_world_style"):
		game.set_world_style(def)
	if game != null:
		game.chunks.reset_all()


func _apply_palette() -> void:
	if game == null:
		return
	var mat: ShaderMaterial = game.terrain.material_override
	var pal: Dictionary = def["pal"]
	for k in ["deepest", "deep", "shallow", "sand", "sand_wet", "grass", "grass_light", "forest"]:
		var c: Color = pal[k]
		mat.set_shader_parameter(k.to_upper(), Vector3(c.r, c.g, c.b))
	mat.set_shader_parameter("frozen", pal["frozen"])
	StackBatch.water_frozen = pal["frozen"]
	mat.set_shader_parameter("bound_half", half)


func time_of_day() -> float:
	return float(def["time"])


func spawn_alt() -> float:
	return float(def["alt"])


func cloud_amount() -> float:
	return float(def["clouds"])


## How far outside the battle area (world units, <0 = inside).
func outside(p: Vector3) -> float:
	return maxf(absf(p.x), absf(p.z)) - half
