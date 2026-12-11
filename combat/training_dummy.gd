class_name TrainingDummy
extends StaticBody3D
## A target for trying combos in test scenes: shows its HP and the last hit,
## says "terminated" when its HP runs out and stands back up after a moment.
## Layer: enemy (3). Its Hurtbox sees player_hitbox (5).

@export var health: HealthComponent
@export var hurtbox: Hurtbox
@export var label: Label3D
## Seconds before a finished dummy is back to full HP.
@export var respawn_time: float = 1.5

## Hits taken since the scene started (tests read this).
var hits: int = 0
var last_damage: int = 0


func _ready() -> void:
	hurtbox.hit.connect(_on_hit)
	health.died.connect(_on_died)
	_show()


func _on_hit(hitbox: Hitbox) -> void:
	hits += 1
	last_damage = hitbox.damage
	_show()


func _on_died() -> void:
	label.text = "terminated"
	await get_tree().create_timer(respawn_time).timeout
	health.reset()
	_show()


func _show() -> void:
	label.text = "%d / %d\n-%d" % [health.current_hp, health.max_hp, last_damage] if hits > 0 \
		else "%d / %d" % [health.current_hp, health.max_hp]
