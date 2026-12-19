class_name ClueBook
extends RefCounted
## The clue cards the player has found this run (1a, 3a, x 19 Dec 2026). A terminal's `hint`
## shows only the hints whose card is here; NPC tasks add the cards. Static like LearnedLog, so
## it survives scene changes; GameState clears it when a new run starts.

static var _ids: PackedStringArray = []


## Records a found card; the same card twice changes nothing. False if it was already here.
static func add(id: StringName) -> bool:
	if String(id) == "" or has(id):
		return false
	_ids.append(String(id))
	return true


static func has(id: StringName) -> bool:
	return String(id) in _ids


static func ids() -> PackedStringArray:
	return _ids.duplicate()


static func count() -> int:
	return _ids.size()


static func clear() -> void:
	_ids = PackedStringArray()


## For the save: the found cards come back in the same order.
static func restore(ids_found: Array) -> void:
	clear()
	for id: Variant in ids_found:
		add(StringName(str(id)))
