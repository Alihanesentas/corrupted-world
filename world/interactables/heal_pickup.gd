class_name HealPickup
extends PickupItem
## A heal pickup (7.6): gives `amount` HP to the player's HealthComponent. Not taken while
## health is full or the player is dead, so it waits for when it is needed.


func _apply(player: Player) -> bool:
	var health := player.health
	if health == null or health.is_dead() or health.current_hp >= health.max_hp:
		return false
	health.heal(amount)
	return true
