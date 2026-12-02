extends Node
## Autoload "Profile": the player's persistent progress - the story
## campaign (Campaign: missions done, best ratings) and, later, Ліда's
## upgrades bought with rating points (stage 8).
##
## Data layer: all reads/writes go through `storage` (an object with
## load_data() -> Dictionary and save_data(Dictionary)). LocalStorage writes
## JSON to user://.

class LocalStorage:
	const PATH := "user://profile.json"

	func load_data() -> Dictionary:
		if not FileAccess.file_exists(PATH):
			return {}
		var f := FileAccess.open(PATH, FileAccess.READ)
		if f == null:
			return {}
		var d = JSON.parse_string(f.get_as_text())
		return d if d is Dictionary else {}

	func save_data(d: Dictionary) -> void:
		var f := FileAccess.open(PATH, FileAccess.WRITE)
		if f != null:
			f.store_string(JSON.stringify(d, "\t"))

## 2: campaign only (ranks, coins, missions and the old hangar are gone).
const VERSION := 2

var storage = LocalStorage.new()
var data := {}
var _dirty := false


func _ready() -> void:
	data = _defaults()
	var loaded: Dictionary = storage.load_data()
	# keep only what the campaign uses from an older profile
	if loaded.get("campaign") is Dictionary:
		_merge(data["campaign"], loaded["campaign"])
	if loaded.get("upgrades") is Dictionary and int(loaded.get("version", 1)) >= 2:
		data["upgrades"] = loaded["upgrades"]
	data["version"] = VERSION


func _defaults() -> Dictionary:
	return {
		"version": VERSION,
		# story campaign (Campaign): mission id -> done / best rating 1..10
		"campaign": {"done": {}, "best": {}},
		# Ліда's upgrades (stage 8): plane id -> {engine, armor, guns, missiles}
		"upgrades": {},
	}


func _merge(dst: Dictionary, src: Dictionary) -> void:
	for k in src:
		if dst.has(k) and dst[k] is Dictionary and src[k] is Dictionary:
			_merge(dst[k], src[k])
		else:
			dst[k] = src[k]


func save() -> void:
	storage.save_data(data)
	_dirty = false


## Save if something changed since the last save (menus, leaving the app).
func flush() -> void:
	if _dirty:
		save()


## Upgrade levels of a plane (Planes.stats); none until Ліда's upgrades.
func levels(plane: int) -> Dictionary:
	if plane < 0 or plane >= Planes.LIST.size():
		return {}
	var u: Dictionary = data["upgrades"].get(Planes.LIST[plane]["id"], {})
	return u.duplicate()


func reset_all() -> void:
	data = _defaults()
	save()
