class_name ComboTracker
extends RefCounted
## Remembers where a combo is and picks the next hit for a button press.
## Rule: the step count (hits so far) is the index. Same weapon again ->
## its chain[step]; a switch -> the new weapon's links[step - 1].
## No hit left at that index means the combo is over.

## Hits done in the current combo.
var step: int = 0
## Weapon of the last hit, null before the first one.
var last_weapon: WeaponData = null


## The hit a press of `weapon` would start now, or null if the combo has none.
func next_attack(weapon: WeaponData) -> AttackData:
	if weapon == null:
		return null
	if step == 0:
		return _at(weapon.chain, 0)
	if weapon == last_weapon:
		return _at(weapon.chain, step)
	return _at(weapon.links, step - 1)


## Call when the hit from next_attack(weapon) actually starts.
func advance(weapon: WeaponData) -> void:
	step += 1
	last_weapon = weapon


func reset() -> void:
	step = 0
	last_weapon = null


func _at(list: Array[AttackData], index: int) -> AttackData:
	return list[index] if index < list.size() else null
