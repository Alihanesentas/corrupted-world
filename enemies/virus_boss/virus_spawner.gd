class_name VirusSpawner
extends Node
## What the Virus puts into the arena (9.3): Bugs it calls in phase 1-2 and glitch zones in
## phase 2-3. Keeps track of them, so a reset fight or the boss's death can clear the arena.
## Things are added next to the boss (its parent), not under it, so they do not turn with it.

@export var boss: Node3D

@export_group("Summon")
## The minion (y's Bug). Only used here, never changed.
@export var minion_scene: PackedScene
## One Bug per call (B6, x 18 Dec 2026: two Bugs and the boss together left no room to dodge).
@export var summon_count: int = 1
## Damage of a called Bug's bite (its own data says 10; the boss's Bugs bite softer, B6).
@export var minion_bite_damage: int = 5
## HP the player gets back for finishing a called Bug with a takedown (B6).
@export var takedown_heal: int = 15
## Metres from the boss where minions appear (on the walk map).
@export var summon_radius: float = 5.0

@export_group("Glitch")
@export var zone_scene: PackedScene
## Zones per Glitch: one where the player will be, the rest around the player.
@export var zones_per_cast: int = 3
## Metres around the player the extra zones land in.
@export var zone_spread: float = 7.0
## Seed for the scatter; 0 = random every run.
@export var rng_seed: int = 0

var minions: Array[Node3D] = []
var zones: Array[Node3D] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	if rng_seed != 0:
		_rng.seed = rng_seed


## Live minions. Drops the ones the player killed: a freed Bug stays in the list until here.
func alive_minions() -> int:
	for i in range(minions.size() - 1, -1, -1):
		if not _is_alive(minions[i]):
			minions.remove_at(i)
	return minions.size()


## Calls summon_count minions on a circle around the boss, sent straight at target.
func summon(target: Node3D) -> void:
	if minion_scene == null:
		return
	var start := _rng.randf() * TAU
	for i in summon_count:
		var angle := start + TAU * i / float(summon_count)
		var spot := boss.global_position + Vector3(sin(angle), 0.0, cos(angle)) * summon_radius
		var minion := minion_scene.instantiate() as Node3D
		boss.get_parent().add_child(minion)
		minion.global_position = _on_walk_map(spot)
		minions.append(minion)
		_soften(minion, target)
		_send_at.call_deferred(minion, target)


## The boss's Bugs: a softer bite, and a takedown on one heals the player. The Bug scene
## stays y's and unchanged: only this instance's hitbox and signals are touched.
func _soften(minion: Node3D, target: Node3D) -> void:
	var bite := minion.get_node_or_null("AttackHitbox") as Hitbox
	if bite != null:
		bite.damage = minion_bite_damage
	var takedown := minion.get_node_or_null("TakedownTarget") as TakedownTarget
	if takedown != null and target != null:
		takedown.executed.connect(_heal.bind(target))


func _heal(target: Node3D) -> void:
	if not is_instance_valid(target):
		return
	var health := target.get_node_or_null("HealthComponent") as HealthComponent
	if health != null and not health.is_dead():
		health.heal(takedown_heal)


## Glitch zones: the first at aim (where the player will be), the rest scattered around it.
func cast_zones(aim: Vector3, around: Vector3) -> void:
	if zone_scene == null:
		return
	for i in zones_per_cast:
		var spot := aim
		if i > 0:
			var angle := _rng.randf() * TAU
			spot = around + Vector3(sin(angle), 0.0, cos(angle)) * _rng.randf_range(2.5, zone_spread)
		var zone := zone_scene.instantiate() as Node3D
		boss.get_parent().add_child(zone)
		zone.global_position = _on_walk_map(spot)
		zones.append(zone)
		zone.tree_exiting.connect(zones.erase.bind(zone))


## Removes every minion and zone (reset fight, boss dead).
func clear() -> void:
	# Untyped on purpose: a freed node cannot be put in a Node3D variable.
	for node: Variant in minions + zones:
		if _is_alive(node):
			node.queue_free()
	minions.clear()
	zones.clear()


## Untyped on purpose: a typed Node3D parameter errors on a freed instance ("Object to Object").
static func _is_alive(node: Variant) -> bool:
	return is_instance_valid(node) and not (node as Node).is_queued_for_deletion()


## A called minion does not wander first: it runs to where the player is now.
func _send_at(minion: Node3D, target: Node3D) -> void:
	if not is_instance_valid(minion) or target == null or not is_instance_valid(target):
		return
	var machine := minion.get("state_machine") as StateMachine
	if machine == null:
		return
	# Its own machine starts one step after _ready (StateMachine._start is deferred).
	await get_tree().process_frame
	if is_instance_valid(minion) and machine.has_state(&"Investigate"):
		var speed: float = minion.call("chase_speed") if minion.has_method("chase_speed") else 3.5
		machine.transition_to(&"Investigate", {"position": target.global_position, "speed": speed})


## The closest point on the walk map, so nothing lands inside a pillar.
func _on_walk_map(point: Vector3) -> Vector3:
	var map := boss.get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map) == 0:
		return point
	var snapped := NavigationServer3D.map_get_closest_point(map, point)
	return snapped if snapped.distance_to(point) < 4.0 else point
