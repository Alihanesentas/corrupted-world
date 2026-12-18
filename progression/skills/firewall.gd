class_name Firewall
extends SkillEffect
## Firewall (skill 4, level 3): a barrier around the player for `duration` game seconds.
## Nothing hurts the player while it stands (HealthComponent i-frames), and every
## enemy that touches it is pushed away: the Hitbox (1.8 m sphere) is switched on again
## every push_interval, and each switch-on hits a target once, so an enemy that keeps
## walking in is pushed out again. The hit is skill.attack: 1 damage (so the enemy plays
## its own hit reaction) with a strong knockback, not scaled by Power.

@export var duration: float = 2.5
## Game seconds between two pushes of the same enemy.
@export var push_interval: float = 0.5
## Real seconds the shell takes to grow in and to fade out.
@export var fade_time: float = 0.15

@onready var _hitbox: Hitbox = $Hitbox
@onready var _shell: MeshInstance3D = $Shell

var _time_left: float = 0.0
var _next_push: float = 0.0


func _ready() -> void:
	_shell.visible = false
	set_physics_process(false)


func run() -> void:
	load_attack(_hitbox, false)
	player.health.make_invulnerable(duration)
	_time_left = duration
	_next_push = 0.0
	_show_shell()
	set_physics_process(true)


func is_up() -> bool:
	return is_physics_processing()


func _physics_process(delta: float) -> void:
	_time_left -= delta
	if _time_left <= 0.0 or player.health.is_dead():
		_finish()
		return
	_next_push -= delta
	if _next_push <= 0.0:
		_next_push = push_interval
		# A short switch-on: everything inside now is pushed once.
		pulse(_hitbox, minf(0.1, push_interval * 0.5))


func _finish() -> void:
	set_physics_process(false)
	_hitbox.set_active(false)
	_hide_shell()


func _show_shell() -> void:
	_shell.visible = true
	_shell.scale = Vector3.ONE * 0.2
	var tween := create_tween()
	tween.tween_property(_shell, "scale", Vector3.ONE, fade_time) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)


func _hide_shell() -> void:
	var tween := create_tween()
	tween.tween_property(_shell, "scale", Vector3.ONE * 1.3, fade_time)
	tween.tween_callback(_shell.hide)
