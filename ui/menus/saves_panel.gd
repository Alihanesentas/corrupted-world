class_name SavesPanel
extends VBoxContainer
## The pause menu's Saves screen (x 19 Dec 2026, decisions all a): `git log` of the save, newest
## first, HEAD marked. Choosing a commit is `git checkout <hash>`: the game scene starts again
## and SaveController puts that commit's state back. Back returns to the pause buttons.

signal closed

## Commits listed (the newest ones).
const SHOWN := 8

var _list: VBoxContainer
var _back: Button


func _ready() -> void:
	add_theme_constant_override(&"separation", 4)
	var title := Label.new()
	title.text = "$ git log --oneline"
	add_child(title)
	_list = VBoxContainer.new()
	add_child(_list)
	_back = Button.new()
	_back.text = "> back"
	_back.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_back.pressed.connect(closed.emit)
	add_child(_back)


## Rebuilds the list from the save and focuses the newest commit (or Back).
func refresh() -> void:
	for child in _list.get_children():
		child.queue_free()
	var entries := SaveRepo.log_entries().slice(0, SHOWN)
	if entries.is_empty():
		var none := Label.new()
		none.text = "fatal: your current branch 'main' does not have any commits yet"
		none.add_theme_color_override(&"font_color", Color(0.45, 0.6, 0.5))
		_list.add_child(none)
	for c: Dictionary in entries:
		var b := Button.new()
		b.text = line_for(c)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(choose.bind(String(c.hash)))
		_list.add_child(b)
	var first: Control = _list.get_child(0) as Button if not entries.is_empty() else _back
	first.grab_focus.call_deferred()


## "* 3f2a1c (HEAD) checkpoint: hub  5 min ago".
static func line_for(c: Dictionary) -> String:
	var mark := " (HEAD)" if c.hash == SaveRepo.head else ""
	var ago := int(Time.get_unix_time_from_system()) - int(c.get("time", 0))
	var when := "%d min ago" % (ago / 60) if ago < 3600 else "%d h ago" % (ago / 3600)
	return "* %s%s %s  %s" % [c.hash, mark, c.message, when]


## `git checkout <hash>` and back into the game at that commit.
func choose(hash: String) -> void:
	if SaveRepo.checkout(hash):
		GameState.restart_game()
