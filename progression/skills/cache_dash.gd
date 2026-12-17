class_name CacheDash
extends SkillEffect
## Cache Dash (7.3, Memory): a straight dash toward the mouse aim, through enemies. The
## player is untouchable for the whole dash and a hitbox around the body hits every
## enemy passed once (damage from skill.attack, scaled by Power).
## Drives the player only through its public API: every physics frame the push is set
## again with clear_knockback + apply_knockback, so the speed stays flat (knockback
## friction would slow it), and the states keep steering their own velocity on top.

@export var distance: float = 6.0
@export var duration: float = 0.3
## Physics layer the body stops colliding with during the dash (3 = enemy).
@export_range(1, 32) var pass_through_layer: int = 3
## Flash on the player's model while dashing.
@export var flash_color: Color = Color(0.45, 0.9, 1.0)

@onready var _hitbox: Hitbox = $Hitbox

var _dir: Vector3 = Vector3.ZERO
var _time_left: float = 0.0


func _ready() -> void:
	set_physics_process(false)


func run() -> void:
	_dir = player.combat.aim_direction_free()
	player.face_now(_dir)
	_time_left = duration
	player.health.make_invulnerable(duration)
	player.set_collision_mask_value(pass_through_layer, false)
	load_attack(_hitbox)
	_hitbox.set_active(true)
	var model := player.get_node_or_null(^"PlayerModel") as Node3D
	if model:
		HitFlash.flash(model, flash_color, duration)
	_push()
	set_physics_process(true)


func _physics_process(delta: float) -> void:
	_time_left -= delta
	if _time_left <= 0.0 or player.health.is_dead() \
			or player.state_machine.get_current_name() == &"Takedown":
		_finish()
		return
	_push()


func is_dashing() -> bool:
	return is_physics_processing()


func _push() -> void:
	player.clear_knockback()
	player.apply_knockback(_dir * (distance / duration))


func _finish() -> void:
	set_physics_process(false)
	player.clear_knockback()
	player.set_collision_mask_value(pass_through_layer, true)
	_hitbox.set_active(false)
