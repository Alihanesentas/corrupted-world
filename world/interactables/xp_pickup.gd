class_name XpPickup
extends PickupItem
## A data pickup (7.6): gives `amount` XP through Progression; always taken.


func _apply(_player: Player) -> bool:
	Progression.add_xp(amount)
	return true
