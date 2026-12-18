class_name ComboList
extends VBoxContainer
## The two finisher rows on Tab, using the current weapon slots for each press.

@export var locked_colour: Color = Color(0.61, 0.68, 0.61)

@onready var _to_cable: Label = $ToCable
@onready var _to_blade: Label = $ToBlade


func refresh() -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player == null or player.combat == null:
		return
	var blade: String = _button(player.combat, ComboUnlocks.BLADE)
	var cable: String = _button(player.combat, ComboUnlocks.CABLE)
	var rules: ComboUnlocks = Progression.combo_unlocks
	_show_route(_to_cable, "Blade > Cable", blade, cable, rules.blade_to_cable)
	_show_route(_to_blade, "Cable > Blade", cable, blade, rules.cable_to_blade)


func _button(combat: PlayerCombat, weapon_id: StringName) -> String:
	if combat.left_weapon != null and combat.left_weapon.id == weapon_id:
		return ControlsList.action_keys(&"attack_light")
	if combat.right_weapon != null and combat.right_weapon.id == weapon_id:
		return ControlsList.action_keys(&"attack_heavy")
	return ""


func _show_route(row: Label, title: String, first: String, last: String, required: int) -> void:
	var sequence: String = "Equip both weapons"
	if not first.is_empty() and not last.is_empty():
		sequence = "%s %s %s %s" % [first, first, first, last]
	var unlocked: bool = Progression.level >= required
	var status: String = "UNLOCKED" if unlocked else "LOCKED · LV %d" % required
	row.text = "%-16s %-20s %s" % [title, sequence, status]
	if unlocked:
		row.remove_theme_color_override(&"font_color")
	else:
		row.add_theme_color_override(&"font_color", locked_colour)
