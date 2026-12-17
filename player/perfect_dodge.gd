class_name PerfectDodge
extends Node
## Rewards a dodge made just before an enemy hit (x, 17 Dec 2026: a counter window, no slow
## motion). When a dodge starts, a "ghost" area shaped like the player's hurtbox stays where
## the player stood. If an enemy hitbox comes out on that spot within perfect_window, the hit
## would have landed: the dodge was perfect. The player glows blue and the next hit started
## within counter_window deals counter_damage times the damage and pushes harder.

## A dodge was perfect; `hitbox` is the enemy hit that was dodged.
signal perfect_dodged(hitbox: Hitbox)
## A counter hit started (the hit after a perfect dodge).
signal counter_started(attack: AttackData)

@export var player: Player
@export var state_machine: StateMachine
@export var combat: PlayerCombat
@export var model: Node3D

@export_group("Timing")
## Seconds after the dodge starts in which an enemy hit on the old spot counts.
@export var perfect_window: float = 0.3
## Seconds after a perfect dodge in which the next hit is a counter.
@export var counter_window: float = 0.9

@export_group("Counter")
## Damage multiplier of the counter hit.
@export var counter_damage: float = 2.0
## Knockback multiplier of the counter hit (the enemy reels further).
@export var counter_knockback: float = 2.0
## Hit stop multiplier of the counter hit (it lands heavier).
@export var counter_hit_stop: float = 2.0

@export_group("Ghost")
## Shape of the spot left behind; should match the hurtbox, a little larger is kinder.
@export var ghost_radius: float = 0.5
@export var ghost_height: float = 1.8
## Physics layer value of enemy hitboxes (enemy_hitbox = 6 -> 32).
@export_flags_3d_physics var enemy_hitbox_mask: int = 32

@export_group("Look")
@export var glow_color: Color = Color(0.3, 0.7, 1.0, 0.9)
@export var glow_time: float = 0.35

var _ghost: Area3D
var _ghost_left: float = 0.0
var _counter_until_ms: int = -100000
var _glow: StandardMaterial3D
var _glow_tween: Tween


func _ready() -> void:
	_make_ghost()
	state_machine.state_changed.connect(_on_state_changed)
	# Deferred: PlayerStatLink (7.2) rewrites the hitbox damage on the same signal; the
	# counter must multiply the final value. The hit lands well after this frame.
	combat.attack_started.connect(_on_attack_started, CONNECT_DEFERRED)


func _physics_process(delta: float) -> void:
	if _ghost_left <= 0.0:
		return
	_ghost_left -= delta
	if _ghost_left <= 0.0:
		_ghost.set_deferred("monitoring", false)


## True while the next hit would be a counter.
func counter_ready() -> bool:
	return Time.get_ticks_msec() <= _counter_until_ms


func _on_state_changed(_from: StringName, to: StringName) -> void:
	if to != &"Dodge":
		return
	_ghost.global_position = player.global_position
	_ghost_left = perfect_window
	_ghost.set_deferred("monitoring", true)


func _on_ghost_hit(area: Area3D) -> void:
	var hitbox := area as Hitbox
	if hitbox == null or _ghost_left <= 0.0 or counter_ready():
		return
	_ghost_left = 0.0
	_ghost.set_deferred("monitoring", false)
	_counter_until_ms = Time.get_ticks_msec() + int(counter_window * 1000.0)
	_flash()
	perfect_dodged.emit(hitbox)


## The hit after a perfect dodge: its hitbox (already set up by PlayerCombat) hits harder.
func _on_attack_started(attack: AttackData) -> void:
	if not counter_ready():
		return
	_counter_until_ms = -100000  # one counter per perfect dodge
	var active := combat.cable_hitbox if attack.cable_move != AttackData.CableMove.NONE else combat.hitbox
	active.damage = roundi(active.damage * counter_damage)
	active.knockback *= counter_knockback
	active.hit_stop = minf(active.hit_stop * counter_hit_stop, 0.3)
	_flash()
	counter_started.emit(attack)


func _make_ghost() -> void:
	_ghost = Area3D.new()
	_ghost.name = "DodgeGhost"
	_ghost.top_level = true
	_ghost.collision_layer = 0
	_ghost.collision_mask = enemy_hitbox_mask
	_ghost.monitorable = false
	_ghost.monitoring = false
	var capsule := CapsuleShape3D.new()
	capsule.radius = ghost_radius
	capsule.height = ghost_height
	var shape := CollisionShape3D.new()
	shape.shape = capsule
	shape.position.y = ghost_height * 0.5
	_ghost.add_child(shape)
	add_child(_ghost)
	_ghost.area_entered.connect(_on_ghost_hit)


## Blue glow on the player's meshes (material overlay), fading out.
func _flash() -> void:
	if model == null:
		return
	if _glow == null:
		_glow = StandardMaterial3D.new()
		_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			if mesh.material_overlay == null:
				mesh.material_overlay = _glow
	if _glow_tween != null:
		_glow_tween.kill()
	_glow.albedo_color = glow_color
	_glow_tween = create_tween()
	_glow_tween.tween_property(_glow, "albedo_color:a", 0.0, glow_time)
