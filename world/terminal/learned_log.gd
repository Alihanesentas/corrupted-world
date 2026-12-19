class_name LearnedLog
extends RefCounted
## What the player learned this run (12.17): one line per chapter, in the order solved. Terminals
## add a line when their task commits, the circuit panel when a puzzle is solved; the victory
## screen reads them. Static, so it needs no autoload and survives scene changes; GameState
## clears it when a new run starts.

static var _chapters: PackedStringArray = []
static var _lines: Dictionary = {}


## Records one chapter. Empty text is skipped; the same chapter again replaces its text and keeps
## its place in the list.
static func add(chapter: String, text: String) -> void:
	if chapter.strip_edges() == "" or text.strip_edges() == "":
		return
	if not _lines.has(chapter):
		_chapters.append(chapter)
	_lines[chapter] = text.strip_edges()


static func clear() -> void:
	_chapters = PackedStringArray()
	_lines = {}


static func count() -> int:
	return _chapters.size()


## "05 PROCESSES   ps lists ..." for each chapter, ready for the victory screen.
static func lines() -> PackedStringArray:
	var out: PackedStringArray = []
	for chapter in _chapters:
		out.append("%s  %s" % [short_title(chapter), _lines[chapter]])
	return out


## "CHAPTER 05 // PROCESSES" -> "05 PROCESSES"; any other text stays as it is.
static func short_title(chapter: String) -> String:
	var title := chapter.strip_edges()
	if title.begins_with("CHAPTER "):
		title = title.substr(8).replace(" // ", " ")
	return title


## For the save (SaveState): the chapters in order with their lines.
static func to_dict() -> Dictionary:
	return {"chapters": Array(_chapters), "lines": _lines.duplicate()}


static func from_dict(data: Dictionary) -> void:
	clear()
	for chapter: Variant in data.get("chapters", []):
		add(String(chapter), String((data.get("lines", {}) as Dictionary).get(chapter, "")))
