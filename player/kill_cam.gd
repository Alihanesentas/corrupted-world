class_name KillCam
extends Node
## Kill cam (4.13): now and then, when the player kills an enemy in the middle of a
## crowd, the game drops into a short slow motion. Not on every kill: it needs a crowd,
## wins a dice roll and waits out a cooldown. No camera close-up (x, 16 Dec 2026).
## Slow motion goes through GameTime.

signal triggered(victim: Node3D)

@export var player: Player
@export var combat: PlayerCombat
@export var enabled: bool = true
## Living enemies (not counting the victim) within `radius` of it that make a crowd.
@export var crowd_min: int = 3
## Crowd radius around the victim, in metres.
@export var radius: float = 8.0
## Chance a crowd kill slows the game (0.35 = about one kill in three).
@export_range(0.0, 1.0) var chance: float = 0.35
## Game speed during the slow motion (0.3 = under a third of normal speed).
@export_range(0.05, 1.0) var slow_scale: float = 0.3
## Length in real seconds. Short, so the fight does not drag.
@export var duration: float = 0.5
## Real seconds before it may trigger again.
@export var cooldown: float = 6.0

var _ready_at_ms: int = 0


func _ready() -> void:
	Events.hit_landed.connect(_on_hit_landed)


func _on_hit_landed(hitbox: Hitbox, hurtbox: Hurtbox, killed: bool) -> void:
	if not killed:
		return
	if hitbox != combat.hitbox and hitbox != combat.cable_hitbox:
		return  # not the player's hit
	var victim := hurtbox.owner as Node3D
	if victim:
		try_slow(victim, slow_scale, duration)


## Slows the game for `real_seconds` if this kill is in a crowd, the dice say yes and
## the cooldown is over. Takedown kills call it too, with their own speed and length.
func try_slow(victim: Node3D, scale: float, real_seconds: float) -> bool:
	if not enabled or Time.get_ticks_msec() < _ready_at_ms:
		return false
	if living_near(victim) < crowd_min or randf() >= chance:
		return false
	_ready_at_ms = Time.get_ticks_msec() + int((real_seconds + cooldown) * 1000.0)
	GameTime.request(scale, real_seconds)
	triggered.emit(victim)
	return true


## Runs once per kill, not every frame: counts living enemies other than the
## victim inside the radius.
func living_near(victim: Node3D) -> int:
	var count := 0
	for node in get_tree().get_nodes_in_group(&"enemy"):
		var enemy := node as Node3D
		if enemy == null or enemy == victim or not is_instance_valid(enemy):
			continue
		var health := enemy.get_node_or_null(^"HealthComponent") as HealthComponent
		if health and health.is_dead():
			continue
		if enemy.global_position.distance_to(victim.global_position) <= radius:
			count += 1
	return count
