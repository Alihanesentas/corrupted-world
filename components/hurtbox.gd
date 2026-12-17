class_name Hurtbox
extends Area3D
## The part of a body that can be hit. When an active Hitbox overlaps it, the
## damage goes to the owner's HealthComponent and `hit` tells the owner to react
## (knockback, hit animation). Teams are kept apart by the mask: the player's
## Hurtbox only sees enemy_hitbox (6), enemies' only see player_hitbox (5).
## Layer: hurtbox (7).

## Emitted only when the damage was applied (not while invulnerable or dead).
signal hit(hitbox: Hitbox)

@export var health: HealthComponent


func _ready() -> void:
	monitorable = false
	area_entered.connect(_on_area_entered)


func _on_area_entered(area: Area3D) -> void:
	var hitbox := area as Hitbox
	if hitbox == null or health == null:
		return
	if not hitbox.reaches(global_position):
		return  # beside or behind a one-sided attack
	if health.take_damage(hitbox.damage, hitbox):
		hit.emit(hitbox)
		Events.hit_landed.emit(hitbox, self, health.is_dead())


## Direction to push the owner, flat on the ground, away from the hitbox.
func knockback_from(hitbox: Hitbox) -> Vector3:
	var away := global_position - hitbox.global_position
	away.y = 0.0
	if away.length_squared() < 0.0001:
		return Vector3.ZERO
	return away.normalized() * hitbox.knockback
