class_name Bases
extends Node3D
## The ground targets: both sides' ground forces along the valley
## (GroundForces). Every structure is a target (pos/active + take_damage);
## AA guns fire flak at enemy planes; while a team's radar stands, that team
## sees enemies on the minimap.

## TANK .. HOWITZER: the mountain front's ground units (GroundForces).
enum { AIRFIELD, AA, RADAR, BUNKER, HANGAR, FUEL, TANK, HEAVY_TANK, TRUCK, JEEP, PILLBOX, HOWITZER }
const KIND_NAMES := ["AIRFIELD", "AA GUN", "RADAR", "BUNKER", "HANGAR", "FUEL TANK", "TANK", "HEAVY TANK", "TRUCK", "JEEP", "PILLBOX", "HOWITZER"]
const HP := [90.0, 30.0, 50.0, 40.0, 60.0, 25.0, 30.0, 45.0, 10.0, 6.0, 40.0, 16.0]
const BOOM := [2.5, 1.5, 2.5, 2.5, 2.5, 2.5, 1.6, 1.9, 1.2, 0.9, 1.6, 1.1]
## Scenery mode (TEAM DOGFIGHT / DUEL on military maps): AA guns stay quiet.
var passive := false
## Ground war on the mountain map (null until first used).
var ground: GroundForces

class Structure:
	var kind := 0
	var team := 0
	var pos := Vector3.ZERO # world, roof centre (aim point)
	var box := AABB() # world bounds
	var hp := 10.0
	var max_hp := 10.0
	var active := true
	var node: MeshInstance3D
	var rubble: MeshInstance3D
	var fire_cd := 1.0
	var bases: Node

	func take_damage(d: float, src: Object) -> void:
		if not active:
			return
		hp -= d
		if src != null and is_instance_valid(src) and "base_damage" in src:
			src.base_damage += d
		if hp <= 0.0:
			active = false
			bases.destroyed(self, src)

var structures: Array[Structure] = []
var centers := [Vector3.ZERO, Vector3.ZERO]
var game: Node
var fleet: Fleet
var combat: Combat
var fx: Fx
var rng := RandomNumberGenerator.new()


func kind_name(k: int) -> String:
	return KIND_NAMES[k]


func clear() -> void:
	passive = false
	for s in structures:
		if is_instance_valid(s.node):
			s.node.queue_free()
		if is_instance_valid(s.rubble):
			s.rubble.queue_free()
	structures.clear()
	if ground != null:
		ground.clear()


## The mountain front: both sides' ground forces along the valley.
func build_ground(mw: MountainWorld, seed_v: int) -> void:
	if ground == null:
		ground = GroundForces.new()
		ground.name = "Ground"
		ground.bases = self
		ground.fx = fx
		add_child(ground)
	ground.build(mw, seed_v)


func has_ground() -> bool:
	return ground != null and not ground.units.is_empty()


func destroyed(s: Structure, src: Object) -> void:
	var boom: float = BOOM[s.kind]
	if s.kind == AA and s is GroundForces.Unit:
		boom = 1.2
	if fx != null:
		fx.explosion(s.pos, boom)
		fx.debris(s.pos, int(8 * boom))
		if not s is GroundForces.Unit:
			fx.add_column(s.pos, 0.8) # units burn on their own (GroundForces)
		Sfx.play_at("big_explode", s.pos, 2.0)
	if src != null and is_instance_valid(src) and "ground_kills" in src:
		src.ground_kills += 1
	if game != null:
		game.on_structure_destroyed(s, src)


# ------------------------------------------------------------------ queries

func alive_targets(team: int) -> Array:
	var out: Array = []
	for s in structures:
		if s.active and s.team == team:
			out.append(s)
	return out


## Team base health 0..1 (sum of structure hp).
func health(team: int) -> float:
	var hp := 0.0
	var mx := 0.0
	for s in structures:
		if s.team == team:
			hp += maxf(0.0, s.hp)
			mx += s.max_hp
	return hp / mx if mx > 0.0 else 0.0


## A team without any radar (the mountain front's ground forces) always sees.
func radar_up(team: int) -> bool:
	var has := false
	for s in structures:
		if s.team == team and s.kind == RADAR:
			has = true
			if s.active:
				return true
	return not has


## Nearest enemy structure for an attacker of `team`.
func target_for(plane: Jet) -> Object:
	var best: Structure = null
	var bd := 1e9
	for s in structures:
		if s.active and s.team != plane.team:
			var d := s.pos.distance_to(plane.position)
			# AA first, then the rest
			if s.kind == AA:
				d *= 0.6
			if d < bd:
				bd = d
				best = s
	return best


## Is this point inside any standing structure (planes crash into them)?
func solid_at(p: Vector3) -> bool:
	for s in structures:
		if s.box.grow(2.0).has_point(p):
			return true
	return false


## Bullet hits on enemy structures.
func hit_test(p: Vector3, team: int, dmg: float, src: Object) -> bool:
	for s in structures:
		if s.active and s.team != team and s.box.grow(3.0).has_point(p):
			s.take_damage(dmg, src)
			return true
	return false


func _process(delta: float) -> void:
	if fleet == null or passive:
		return
	for s in structures:
		if not s.active or s.kind != AA or s is GroundForces.Unit: # units shoot on their own
			continue
		s.fire_cd -= delta
		if s.fire_cd > 0.0:
			continue
		var best: Jet = null
		var bd := 1100.0
		for j in fleet.planes:
			if j.alive and j.team != s.team and j.position.y < 1100.0:
				var d := j.position.distance_to(s.pos)
				if d < bd:
					bd = d
					best = j
		if best == null:
			s.fire_cd = 0.5
			continue
		s.fire_cd = rng.randf_range(1.4, 2.2)
		var predict := best.position + best.forward3() * best.speed * (bd / 360.0) + Vector3(rng.randf_range(-25, 25), rng.randf_range(-15, 15), rng.randf_range(-25, 25))
		combat.lob(s.pos + Vector3(0, 10, 0), predict, 360.0, 8.0, Combat.FLAK, -1, s.team)
