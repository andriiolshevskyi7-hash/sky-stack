class_name WorldMap
extends Node3D
## Applies a campaign map from Maps.LIST (the MountainWorld map): clouds,
## time of day, battle-area boundary; the game builds its world for it
## (Main.set_world_style).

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
	half = float(def["half"])
	if game != null and game.has_method("set_world_style"):
		game.set_world_style(def)


func time_of_day() -> float:
	return float(def["time"])


func spawn_alt() -> float:
	return float(def["alt"])


func cloud_amount() -> float:
	return float(def["clouds"])


## How far outside the battle area (world units, <0 = inside).
func outside(p: Vector3) -> float:
	return maxf(absf(p.x), absf(p.z)) - half
