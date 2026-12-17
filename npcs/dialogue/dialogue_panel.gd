class_name DialoguePanel
extends CanvasLayer
## The conversation box at the bottom centre of the screen (6.1). Shows a list of
## DialogueLines one by one with a typewriter effect; the interact action first
## finishes the line, then goes to the next one, and on the last line closes the box.
## A 2D CanvasLayer is drawn after the 3D image, so the ASCII pass (F2) never turns it
## into glyphs; it does not look at the ASCII state at all and only takes the interact
## action, so toggle_ascii still reaches AsciiPost while a conversation is open.
## Knows nothing about NPCs or game state: DialogueTalker opens and closes it.

## The box closed (last line done, or close() called). Sent once per open().
signal closed
## A line started typing (index from 0).
signal line_shown(index: int, count: int)

## Typewriter speed. 0 = whole line at once.
@export var chars_per_second: float = 40.0
## Hint after a line that has more after it / after the last line.
@export var next_text: String = "next"
@export var close_text: String = "close"
## Shown when the interact action has no key bound.
@export var key_fallback: String = "E"
## Header name when a line and its dialogue both have no speaker.
@export var unknown_speaker: String = "UNKNOWN"

@onready var _box: Control = %Box
@onready var _header: Label = %Header
@onready var _counter: Label = %Counter
@onready var _body: Label = %Body
@onready var _hint: Label = %Hint

var _dialogue: Dialogue
var _lines: Array[DialogueLine] = []
var _index: int = -1
var _shown_chars: float = 0.0


func _ready() -> void:
	_box.visible = false
	set_process(false)
	set_process_input(false)


## Starts showing `lines` (speaker names come from `dialogue`). Nothing happens for an
## empty list. Opening while open starts over without sending closed.
func open(dialogue: Dialogue, lines: Array[DialogueLine]) -> void:
	if lines.is_empty():
		return
	_dialogue = dialogue
	_lines = lines
	_box.visible = true
	set_process_input(true)
	_show_line(0)


## Hides the box and sends closed (only when it was open).
func close() -> void:
	if not is_open():
		return
	_box.visible = false
	_lines = []
	_index = -1
	set_process(false)
	set_process_input(false)
	closed.emit()


func is_open() -> bool:
	return _index >= 0


## True while the current line is still typing.
func is_typing() -> bool:
	return is_open() and _body.visible_characters >= 0


## What one interact press does: finish typing, else next line, else close.
func advance() -> void:
	if not is_open():
		return
	if is_typing():
		_finish_typing()
	elif _index + 1 < _lines.size():
		_show_line(_index + 1)
	else:
		close()


func current_index() -> int:
	return _index


## The text on screen now (header + body as typed + hint), for tests.
func shown_text() -> String:
	if not is_open():
		return ""
	var body := _body.text
	if _body.visible_characters >= 0:
		body = body.left(_body.visible_characters)
	return "%s %s\n%s\n%s" % [_header.text, _counter.text, body, _hint.text]


## _input, not _unhandled_input: the press is taken before the NPC's Interactable
## sees it, so advancing never starts the conversation again. Other actions
## (toggle_ascii, pause, movement) pass through untouched.
func _input(event: InputEvent) -> void:
	if event.is_action_pressed(&"interact"):
		get_viewport().set_input_as_handled()
		advance()


## Only while a line is typing.
func _process(delta: float) -> void:
	_shown_chars += chars_per_second * delta
	if int(_shown_chars) >= _body.get_total_character_count():
		_finish_typing()
	else:
		_body.visible_characters = int(_shown_chars)


func _show_line(index: int) -> void:
	_index = index
	var line := _lines[index]
	var speaker := _dialogue.speaker_of(line) if _dialogue != null else line.speaker
	if speaker.is_empty():
		speaker = unknown_speaker
	_header.text = "> %s.exe" % speaker.to_upper()
	_counter.text = "[%d/%d]" % [index + 1, _lines.size()]
	_body.text = line.text
	_hint.text = ""
	_shown_chars = 0.0
	if chars_per_second <= 0.0:
		_finish_typing()
	else:
		_body.visible_characters = 0
		set_process(true)
	line_shown.emit(index, _lines.size())


func _finish_typing() -> void:
	_body.visible_characters = -1
	set_process(false)
	var last := _index + 1 >= _lines.size()
	_hint.text = "[%s] %s" % [_key_name(), close_text if last else next_text]


## The first key bound to interact, as InteractPrompt shows it.
func _key_name() -> String:
	var keys := ControlsList.action_keys(&"interact").split("/")[0]
	return key_fallback if keys == "-" or keys.is_empty() else keys
