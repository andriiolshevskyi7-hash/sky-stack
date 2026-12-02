class_name Match
extends Node
## Rules around a campaign mission (CampaignRun decides how it ends): the
## start countdown, the clock, spawn points and respawn delays.

enum { CAMPAIGN }
const SPAWN_DIST := 2400.0

var mode := CAMPAIGN
var time_left := 0.0
var elapsed := 0.0
var running := false
var countdown := 0.0
var rng := RandomNumberGenerator.new()
var game: Node


## Respawn delay (seconds) for team t (-1 = no respawn): wingmen come back,
## enemies do not (the player's death ends the mission, CampaignRun).
func respawn_delay(t: int) -> float:
	return 10.0 if t == 0 else -1.0


func configure() -> void:
	rng.randomize()
	mode = CAMPAIGN
	BotNames.reset()


func spawn_point(team: int) -> Array:
	var z := SPAWN_DIST if team == 0 else -SPAWN_DIST
	var yaw := 0.0 if team == 0 else PI
	var alt: float = game.world_map.spawn_alt() if game != null else 360.0
	var p := Vector3(rng.randf_range(-250, 250), alt + rng.randf_range(-60.0, 60.0), z + rng.randf_range(-150, 150))
	return [p, yaw]


func start() -> void:
	elapsed = 0.0
	time_left = 0.0
	countdown = 3.0
	running = true


func update(delta: float) -> void:
	if not running:
		return
	if countdown > 0.0:
		var before := ceili(countdown)
		countdown -= delta
		if ceili(countdown) != before and countdown > 0.0:
			Sfx.play("beep", -6.0, 1.0)
		if countdown <= 0.0:
			Sfx.play("tone", -6.0)
		return
	elapsed += delta
	time_left = elapsed
	game.campaign.update(delta)
