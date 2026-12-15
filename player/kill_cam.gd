class_name KillCam
extends Node
## Kill cam (4.13): when the last hit of a combo kills an enemy and no other
## living enemy is within `radius`, the game slows down and the camera closes in
## on the fight for a moment. Slow motion goes through GameTime, the close-up
## through CameraRig.punch_in. Values are defaults until x tunes them in play.

signal triggered(victim: Node3D)

@export var player: Player
@export var combat: PlayerCombat
@export var enabled: bool = true
## No other living enemy this close to the victim, in metres.
@export var radius: float = 10.0
## Game speed during the kill cam (0.25 = quarter speed).
@export_range(0.05, 1.0) var slow_scale: float = 0.25
## Length in real seconds.
@export var duration: float = 0.9
## Camera distance during the close-up (normal play is about 15 m).
@export var close_distance: float = 7.0
## true = only the combo's last hit (AttackData without next_attack) triggers it.
@export var finishers_only: bool = true
## Real seconds before it may trigger again.
@export var cooldown: float = 2.0

var _ready_at_ms: int = 0


func _ready() -> void:
	Events.hit_landed.connect(_on_hit_landed)


func _on_hit_landed(hitbox: Hitbox, hurtbox: Hurtbox, killed: bool) -> void:
	if not enabled or not killed or Time.get_ticks_msec() < _ready_at_ms:
		return
	if hitbox != combat.hitbox and hitbox != combat.cable_hitbox:
		return  # not the player's hit
	if finishers_only and (combat.current == null or combat.current.next_attack != null):
		return
	var victim := hurtbox.owner as Node3D
	if victim == null or _enemy_near(victim):
		return
	_ready_at_ms = Time.get_ticks_msec() + int((duration + cooldown) * 1000.0)
	GameTime.request(slow_scale, duration)
	if combat.camera_rig:
		var middle := player.global_position.lerp(victim.global_position, 0.5)
		combat.camera_rig.punch_in(middle, close_distance, duration)
	triggered.emit(victim)


## Runs once per kill, not every frame: walks the enemy group for a living one
## other than the victim inside the radius.
func _enemy_near(victim: Node3D) -> bool:
	for node in get_tree().get_nodes_in_group(&"enemy"):
		var enemy := node as Node3D
		if enemy == null or enemy == victim or not is_instance_valid(enemy):
			continue
		var health := enemy.get_node_or_null(^"HealthComponent") as HealthComponent
		if health and health.is_dead():
			continue
		if enemy.global_position.distance_to(victim.global_position) <= radius:
			return true
	return false
