class_name LevelComboTracker
extends ComboTracker
## Keep normal chains and early switches. A locked finisher has no replacement hit.

@warning_ignore("unused_signal") # Emitted by ComboInputGuard and observed by ComboReadout.
signal finisher_blocked


func is_locked(weapon: WeaponData) -> bool:
	if step != 3 or last_weapon == null or weapon == null:
		return false
	return Progression.level < Progression.combo_unlocks.required_level(last_weapon.id, weapon.id)


func next_attack(weapon: WeaponData) -> AttackData:
	if is_locked(weapon):
		return null
	return super.next_attack(weapon)
