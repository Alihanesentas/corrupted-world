class_name TypingScreen
extends Label
## A terminal that types by itself: command lines ("$ ...") go in key by key at a human,
## uneven pace and end with Enter; output lines appear at once. Old lines scroll off the top,
## a block cursor blinks at the end. key_typed tells the keyboard (and its click) each key.

## One key of a command line: a character, " " for space, "\n" for Enter.
signal key_typed(key: String)

## Mean typing speed of command lines.
@export_range(1.0, 60.0, 0.5) var chars_per_second: float = 14.0
## How much each key's delay varies (0 = machine-even, 1 = from nothing to double).
@export_range(0.0, 1.0, 0.05) var jitter: float = 0.6
## Pause after each finished line before the next one shows.
@export_range(0.0, 2.0, 0.05) var line_pause: float = 0.25
@export var cursor: String = "█"
## Seconds the cursor stays on (and off).
@export_range(0.1, 2.0, 0.05) var cursor_blink: float = 0.5

const PROMPT := "$ "

var _source: PackedStringArray = []
var _next: int = 0
var _shown: PackedStringArray = []
var _current: String = ""
var _pos: int = 0
var _wait: float = 0.0
var _typing: bool = false
var _clock: float = 0.0
var _cursor_on: bool = true
## Lines that fit, measured from the size the container gives (max_lines_visible caps the
## text to it, so the text can never make the label grow).
var _fit: int = 1


func _ready() -> void:
	text = ""
	set_process(false)
	# A hidden panel is not laid out: the real size only comes once it is shown.
	resized.connect(_on_resized)


## Clears the screen and types `lines` in a loop until stop() or finish().
func start(lines: PackedStringArray) -> void:
	_source = lines
	_next = 0
	_shown.clear()
	text = ""
	_on_resized()
	_wait = 0.0
	_clock = 0.0
	_typing = not _source.is_empty()
	if _typing:
		_load_next()
	else:
		_current = ""
	set_process(true)
	_refresh()


## Stops typing; the cursor keeps blinking under a last line (e.g. "REPAIR COMPLETE").
func finish(message: String) -> void:
	_typing = false
	_push(_current.substr(0, _pos))
	_current = message
	_pos = message.length()
	_refresh()


## Stops everything (the panel closed).
func stop() -> void:
	_typing = false
	set_process(false)


func is_typing() -> bool:
	return _typing


func _process(delta: float) -> void:
	var changed := false
	_clock += delta
	var on := fmod(_clock, cursor_blink * 2.0) < cursor_blink
	if on != _cursor_on:
		_cursor_on = on
		changed = true
	if _typing:
		_wait -= delta
		while _typing and _wait <= 0.0:
			_step()
			changed = true
	if changed:
		_refresh()


## One key of the current command, or the end of the current line.
func _step() -> void:
	if _pos < _current.length():
		var key := _current[_pos]
		_pos += 1
		key_typed.emit(key)
		_wait += _key_delay(key)
		return
	if _current.begins_with(PROMPT):
		key_typed.emit("\n")
	_push(_current)
	_load_next()
	_wait += line_pause


func _load_next() -> void:
	_current = _source[_next % _source.size()]
	_next += 1
	# Commands are typed after their prompt; output is all there at once.
	_pos = PROMPT.length() if _current.begins_with(PROMPT) else _current.length()


func _key_delay(key: String) -> float:
	var base := 1.0 / chars_per_second
	if key == " ":
		base *= 1.4  # a small breath between words
	return base * randf_range(1.0 - jitter, 1.0 + jitter)


func _push(line: String) -> void:
	_shown.append(line)
	_trim()


func _trim() -> void:
	var keep := maxi(_fit - 1, 0)
	while _shown.size() > keep:
		_shown.remove_at(0)


func _on_resized() -> void:
	_fit = _fit_lines()
	max_lines_visible = _fit
	_trim()
	_refresh()


func _fit_lines() -> int:
	var line_height := maxf(get_line_height(), 1.0)
	return maxi(int(size.y / line_height), 1)


func _refresh() -> void:
	var tail := _current.substr(0, _pos) + (cursor if _cursor_on else "")
	var all := _shown.duplicate()
	all.append(tail)
	text = "\n".join(all)
