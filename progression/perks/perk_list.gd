class_name PerkList
extends VBoxContainer
## The Tab screen's perk lines (x 19 Dec 2026, character growth 1a): while a pick is owed,
## the three offers with their keys ([1] [2] [3], the skill keys) and a line each; then the
## perks already taken. Labels are made on refresh; there are only a few.

@export var font_size: int = 16
@export var offer_colour: Color = Color(1.0, 0.86, 0.45)
@export var taken_colour: Color = Color(0.72, 0.92, 0.74)
@export var muted_colour: Color = Color(0.35, 0.4, 0.35)


## Rewrites the lines for the current level.
func refresh(level: int) -> void:
	for child in get_children():
		child.queue_free()
	var owed := PerkBook.picks_owed(level)
	if owed > 0:
		_line("PICK A PERK (%d waiting): press the number" % owed, offer_colour)
		var offers := PerkBook.offers()
		for i in offers.size():
			_line(offer_text(offers[i], i), offer_colour)
	for id in PerkBook.ids():
		var perk := PerkBook.find(StringName(id))
		if perk:
			_line("+ %-16s %s" % [perk.display_name, perk.text], taken_colour)
	if owed <= 0 and PerkBook.count() == 0:
		var next := (level / PerkBook.PICK_EVERY + 1) * PerkBook.PICK_EVERY
		_line("first perk at LV %d" % next, muted_colour)


## "[1] Checksum (INTEGRITY)  Each kill restores 4 HP."
static func offer_text(perk: PerkData, slot: int) -> String:
	var key := ControlsList.action_keys(StringName("skill_%d" % (slot + 1)))
	var branch := String(StatBlock.Stat.keys()[perk.branch])
	return "[%s] %-16s %-9s %s" % [key, perk.display_name, branch, perk.text]


func _line(text: String, colour: Color) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", colour)
	add_child(label)
