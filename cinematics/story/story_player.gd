class_name StoryPlayer
extends Node
## Plays a StoryReel on a black screen (x 23 Dec 2026, story animation decisions all a): the
## panel's moving ASCII drawing (StoryArt) in the middle, the narrator lines typed under it, a
## short fade between panels and a sound when a panel starts. Holding Esc for `skip_hold`
## seconds skips the rest. CinematicDirector owns one and hides the game while it plays.
## Tests drive it with `step(delta)` instead of real frames.

signal finished(id: StringName, skipped: bool)

@export var skip_hold: float = 1.0
## Seconds of fade at each panel's start and end.
@export var fade: float = 0.35
## Lines shown in the `learned` drawing (CinematicDirector fills it from LearnedLog).
var extra_lines: PackedStringArray = []

var is_playing: bool = false
var panel: StoryPanel
var panel_time: float = 0.0

var _panels: Array[StoryPanel] = []
var _index: int = -1
var _reel: StoryReel
var _hold: float = 0.0
var _skipped: bool = false
var _typed_sound: int = 0
var _manual: bool = false
var _layer: CanvasLayer
var _art: Label
var _story: Label
var _skip_label: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()


## Starts `reel` (the short cut when `short`) and returns when it ends or is skipped.
## `manual`: frames come from step() only (tests). Returns true when it was skipped.
func play(reel: StoryReel, short: bool = false, manual: bool = false) -> bool:
	if reel == null or reel.panels.is_empty() or is_playing:
		return false
	_reel = reel
	_panels = reel.panels_for(short)
	_index = -1
	_skipped = false
	_hold = 0.0
	_manual = manual
	is_playing = true
	_layer.visible = true
	_next()
	await finished
	return _skipped


func skip() -> void:
	if is_playing:
		_skipped = true
		_stop()


func _process(delta: float) -> void:
	if not is_playing or _manual:
		return
	if Input.is_action_pressed(&"ui_cancel") or Input.is_action_pressed(&"pause"):
		_hold += delta
		if _hold >= skip_hold:
			skip()
			return
	else:
		_hold = 0.0
	step(delta)


## Moves the reel on by `delta` seconds and redraws.
func step(delta: float) -> void:
	if not is_playing:
		return
	panel_time += delta
	if panel_time >= panel.duration:
		_next()
		if not is_playing:
			return
	_draw()


## The art label's text now (tests read it).
func art_text() -> String:
	return _art.text


## The narrator text now (tests read it).
func story_text() -> String:
	return _story.text


func _next() -> void:
	_index += 1
	if _index >= _panels.size():
		_stop()
		return
	panel = _panels[_index]
	panel_time = 0.0
	_typed_sound = 0
	_art.add_theme_color_override(&"font_color", panel.colour)
	if panel.sfx != &"":
		UiSfx.play(panel.sfx, -8.0)
	_draw()


func _draw() -> void:
	var t := panel_time / maxf(panel.duration, 0.01)
	var frame := StoryArt.render(panel.scene, t, extra_lines)
	_art.text = StoryArt.glitched(frame, panel.glitch, int(panel_time * 15.0))
	var edge := minf(panel_time, panel.duration - panel_time)
	var alpha := clampf(edge / maxf(fade, 0.01), 0.0, 1.0)
	_art.modulate.a = alpha
	_story.modulate.a = alpha
	_story.text = _typed(panel.lines, panel_time * panel.type_speed)
	var filled := int(clampf(_hold / skip_hold, 0.0, 1.0) * 6.0)
	_skip_label.text = "[hold Esc] skip " + "#".repeat(filled) + ".".repeat(6 - filled)


func _typed(lines: PackedStringArray, chars: float) -> String:
	var shown: PackedStringArray = []
	var left := int(chars)
	for line in lines:
		if left <= 0:
			break
		shown.append(line.substr(0, left))
		left -= line.length() + 4  # a short pause between lines
	var text := "\n".join(shown)
	if text.length() / 3 > _typed_sound:
		_typed_sound = text.length() / 3
		UiSfx.play(&"key", -16.0)
	return text


func _stop() -> void:
	if not is_playing:
		return
	is_playing = false
	_layer.visible = false
	panel = null
	var id := _reel.id if _reel else &""
	finished.emit(id, _skipped)


func _build() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 61
	_layer.visible = false
	add_child(_layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = load("res://ui/theme/terminal_theme.tres")
	_layer.add_child(root)
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(black)
	_art = _label(root, 17)
	_art.set_anchors_preset(Control.PRESET_FULL_RECT)
	_art.offset_bottom = -150.0
	_art.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_art.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_story = _label(root, 20)
	_story.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_story.offset_top = -150.0
	_story.offset_bottom = -40.0
	_story.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_story.add_theme_color_override(&"font_color", Color(0.85, 1.0, 0.9))
	_skip_label = _label(root, 13)
	_skip_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_skip_label.offset_left = -240.0
	_skip_label.offset_top = -30.0
	_skip_label.offset_right = -16.0
	_skip_label.offset_bottom = -8.0
	_skip_label.add_theme_color_override(&"font_color", Color(0.45, 0.55, 0.47))
	root.resized.connect(_fit.bind(root))
	_fit(root)


## Picks the drawing's font size so the whole grid fits the window (a mono glyph is about
## 0.6 of its size wide and 1.35 tall with line spacing).
func _fit(root: Control) -> void:
	var size := root.size if root.size != Vector2.ZERO else Vector2(1152, 648)
	var by_width := (size.x - 40.0) / (StoryArt.WIDTH * 0.6)
	var by_height := (size.y - 190.0) / (StoryArt.HEIGHT * 1.35)
	_art.add_theme_font_size_override(&"font_size", clampi(int(minf(by_width, by_height)), 8, 40))


func _label(parent: Control, size: int) -> Label:
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override(&"font_size", size)
	parent.add_child(label)
	return label
