class_name DefragSweep
extends SkillEffect
## Defrag Sweep (7.3, Storage): one full spin of the cable around the player. Every enemy
## within the Hitbox's 3 m cylinder takes skill.attack's damage (20, grows with Power),
## once per sweep: the hitbox is switched on a single time for the whole spin.
## The arm mesh only shows the spin; the hit does not follow it.

## Game seconds for the one turn; the hitbox stays on for the same time.
@export var spin_time: float = 0.3

@onready var _hitbox: Hitbox = $Hitbox
@onready var _arm: Node3D = $Arm


func _ready() -> void:
	_arm.visible = false


func run() -> void:
	load_attack(_hitbox)
	pulse(_hitbox, spin_time)
	_spin()


func _spin() -> void:
	_arm.visible = true
	_arm.rotation.y = 0.0  # local to the player: starts on its right side
	var tween := create_tween()
	tween.tween_property(_arm, "rotation:y", -TAU, spin_time)
	tween.tween_callback(_arm.hide)
