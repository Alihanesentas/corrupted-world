class_name InventoryScreen
extends CanvasLayer
## Inventory screen (4.11), a terminal-style panel: every weapon as a row with
## its one-line ASCII icon, and for the row under the mouse a turning ASCII
## preview, its hand-drawn ASCII picture, text and combo chain. Left click puts
## the weapon in the left slot, right click in the right one (the attack actions).
## `inventory` (I) opens and closes it; the game pauses while it is open.

@export var inventory: WeaponInventory
## Text colour of weapons not found yet.
@export var locked_colour: Color = Color(0.35, 0.4, 0.35)

@onready var _rows: VBoxContainer = %Rows
@onready var _preview: WeaponPreview = %WeaponPreview
@onready var _art: Label = %Art
@onready var _title: Label = %WeaponName
@onready var _description: Label = %Description
@onready var _chain: Label = %Chain
@onready var _slots: Label = %Slots

var _buttons: Dictionary[WeaponData, Button] = {}


func _ready() -> void:
	visible = false
	inventory.slots_changed.connect(_on_slots_changed)
	inventory.weapon_added.connect(_on_weapon_added)
	_build_rows()
	# `-- --inventory` on the command line starts with it open (screenshots).
	if OS.get_cmdline_user_args().has("--inventory"):
		_set_open.call_deferred(true)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("inventory"):
		_set_open(not visible)
		get_viewport().set_input_as_handled()
	elif visible and event.is_action_pressed("pause"):
		_set_open(false)
		get_viewport().set_input_as_handled()


func _set_open(open: bool) -> void:
	# Not over the pause menu or other screens that paused the game.
	if open and get_tree().paused:
		return
	visible = open
	get_tree().paused = open
	if open:
		var first := inventory.slot(0) if _buttons.has(inventory.slot(0)) else inventory.catalogue[0]
		_buttons[first].grab_focus()


func _build_rows() -> void:
	for child in _rows.get_children():
		child.queue_free()
	_buttons.clear()
	for weapon in inventory.catalogue:
		var row := Button.new()
		row.flat = true
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.mouse_entered.connect(_select.bind(weapon))
		row.focus_entered.connect(_select.bind(weapon))
		row.gui_input.connect(_on_row_input.bind(weapon))
		_rows.add_child(row)
		_buttons[weapon] = row
	_refresh_rows()


func _refresh_rows() -> void:
	for weapon in _buttons:
		var row := _buttons[weapon]
		if inventory.owns(weapon):
			row.text = "%s  %-14s %s" % [_slot_tag(weapon), weapon.ascii_icon, weapon.display_name]
			row.remove_theme_color_override("font_color")
		else:
			row.text = "     %-14s %s" % ["?".repeat(weapon.ascii_icon.length()), "???  (not found)"]
			row.add_theme_color_override("font_color", locked_colour)
	_slots.text = "LEFT CLICK  [L] %s        RIGHT CLICK  [R] %s" % [_name_of(inventory.slot(0)), _name_of(inventory.slot(1))]


func _select(weapon: WeaponData) -> void:
	if weapon == null:
		return
	var known := inventory.owns(weapon)
	_preview.show_model(weapon.preview_model if known else null)
	_art.text = weapon.ascii_art if known else _redacted(weapon.ascii_art)
	var tint := weapon.ascii_style.colour if known and weapon.ascii_style != null else locked_colour
	_art.add_theme_color_override("font_color", tint)
	_title.text = "> %s" % (weapon.display_name if known else "???")
	_description.text = weapon.description if known else "Not found yet."
	var hits := PackedStringArray()
	for attack in weapon.chain:
		hits.append(String(attack.id))
	_chain.text = "chain: %s" % (" > ".join(hits) if known and not hits.is_empty() else "-")


func _on_row_input(event: InputEvent, weapon: WeaponData) -> void:
	if event.is_action_pressed("attack_light"):
		inventory.equip(weapon, 0)
	elif event.is_action_pressed("attack_heavy"):
		inventory.equip(weapon, 1)


func _on_slots_changed(_left: WeaponData, _right: WeaponData) -> void:
	_refresh_rows()


func _on_weapon_added(_weapon: WeaponData) -> void:
	_refresh_rows()


func _slot_tag(weapon: WeaponData) -> String:
	if weapon == inventory.slot(0):
		return "[L]"
	if weapon == inventory.slot(1):
		return "[R]"
	return "   "


func _name_of(weapon: WeaponData) -> String:
	return weapon.display_name if weapon != null else "-"


## The picture of a weapon not found yet: its outline stays, the rest is noise.
func _redacted(art: String) -> String:
	var out := ""
	for c in art:
		out += c if c == " " or c == "\n" else "?"
	return out
