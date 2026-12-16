class_name VirusHurtbox
extends Hurtbox
## The Virus boss's Hurtbox: same as every Hurtbox, but a hit from the weapon the boss has
## learned (VirusHabits) does only `resistance` of its damage (x, 16 Dec 2026: 1a).

## A hit was weakened by the resistance (HUD flash, sound).
signal resisted(weapon_id: StringName)

@export var habits: VirusHabits


func _on_area_entered(area: Area3D) -> void:
	var hitbox := area as Hitbox
	if hitbox == null or health == null:
		return
	var weapon := VirusHabits.weapon_of(hitbox)
	var scale := habits.damage_scale(weapon) if habits != null else 1.0
	var amount := maxi(roundi(hitbox.damage * scale), 1)
	if health.take_damage(amount, hitbox):
		if scale < 1.0:
			resisted.emit(weapon)
		hit.emit(hitbox)
		Events.hit_landed.emit(hitbox, self, health.is_dead())
