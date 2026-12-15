class_name WeaponInventory
extends Node
## The weapons the player owns and which two sit in the click slots (4.11).
## Slot 0 = left click, slot 1 = right click, as in PlayerCombat. Equipping
## writes the slots into PlayerCombat and tells listeners (inventory screen).

## Slots changed (either may be null).
signal slots_changed(left: WeaponData, right: WeaponData)
## A new weapon was picked up.
signal weapon_added(weapon: WeaponData)

@export var combat: PlayerCombat
## Every weapon in the game, in inventory order (shown even before it is found).
@export var catalogue: Array[WeaponData] = []
## Weapons owned from the start (docs/design.md: cable and blade).
@export var owned: Array[WeaponData] = []


func _ready() -> void:
	# The slots start as PlayerCombat's own exports.
	slots_changed.emit.call_deferred(slot(0), slot(1))


func owns(weapon: WeaponData) -> bool:
	return weapon in owned


func slot(index: int) -> WeaponData:
	return combat.weapon_in(index)


## Puts an owned weapon in a slot. If it already sits in the other slot, the
## two swap, so the same weapon is never in both.
func equip(weapon: WeaponData, index: int) -> void:
	if not owns(weapon) or slot(index) == weapon:
		return
	var other := 1 - index
	if slot(other) == weapon:
		_set_slot(other, slot(index))
	_set_slot(index, weapon)
	combat.cancel_attack()
	slots_changed.emit(slot(0), slot(1))


## For pickups (4.12: hook and hammer are found in the world).
func add_weapon(weapon: WeaponData) -> void:
	if owns(weapon):
		return
	owned.append(weapon)
	weapon_added.emit(weapon)


func _set_slot(index: int, weapon: WeaponData) -> void:
	if index == 0:
		combat.left_weapon = weapon
	else:
		combat.right_weapon = weapon
