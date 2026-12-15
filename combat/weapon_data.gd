class_name WeaponData
extends Resource
## One weapon as data: its inventory text, its own chain and the link hits it
## opens with when it comes in after the other slot's weapon
## (docs/design.md, "Weapons and combos").

@export var id: StringName
@export var display_name: String
@export_multiline var description: String

@export_group("Look")
## One-line ASCII icon for the inventory list.
@export var ascii_icon: String
## Hand-drawn ASCII picture for the inventory detail (monospace, any size).
@export_multiline var ascii_art: String
## Colour and glyphs of this weapon in the ASCII view; the same file is put on
## the weapon model's AsciiTag, so it looks the same in hand and in the inventory.
@export var ascii_style: AsciiStyle
## Model turned in the inventory preview. Empty = only the ASCII picture.
@export var preview_model: PackedScene

@export_group("Combo")
## Hits when this weapon's button is pressed again and again; chain[0] also
## starts a combo. chain[n] is hit n + 1.
@export var chain: Array[AttackData] = []
## links[n - 1] is the hit when this weapon comes in after hit n of the
## other weapon, so a combo can switch weapons at any step.
@export var links: Array[AttackData] = []
