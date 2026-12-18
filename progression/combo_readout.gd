extends Label
## Shared by the two progression practice scenes. Report actual hits and equipped slots.

@export var player: Player

var _last_hit: String = "ready"
var _slots: String = ""


func _ready() -> void:
	var combat: PlayerCombat = player.combat
	combat.attack_started.connect(_on_attack_started)
	var tracker := combat.tracker as LevelComboTracker
	if tracker != null:
		tracker.finisher_blocked.connect(_on_finisher_blocked)
	var inventory := player.get_node(^"WeaponInventory") as WeaponInventory
	inventory.slots_changed.connect(_on_slots_changed)
	_on_slots_changed(combat.left_weapon, combat.right_weapon)


func _on_attack_started(attack: AttackData) -> void:
	_last_hit = "hit %d | %s" % [player.combat.tracker.step, attack.id]
	_refresh()


func _on_finisher_blocked() -> void:
	if not _last_hit.ends_with(" | LOCKED"):
		_last_hit += " | LOCKED"
	_refresh()


func _on_slots_changed(left: WeaponData, right: WeaponData) -> void:
	_slots = "[L] %s    [R] %s" % [left.display_name if left else "-", right.display_name if right else "-"]
	_refresh()


func _refresh() -> void:
	var counter: String = "LevelComboTracker" if player.combat.tracker is LevelComboTracker else "ComboTracker (no lock)"
	text = "%s | %s\n%s" % [counter, _last_hit, _slots]
