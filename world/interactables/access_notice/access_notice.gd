class_name AccessNotice
extends CanvasLayer
## A one-line message on screen for a few seconds (7.1: a hidden room's lever before its
## region is repaired). show_text() puts it up and starts the clock again; it fades out after
## `duration`. Death takes it away at once. The game keeps running.

@export_range(0.5, 10.0, 0.1) var duration: float = 3.0
@export_range(0.0, 1.0, 0.05) var fade_time: float = 0.3

@onready var _box: Control = %Box
@onready var _text: Label = %Text

var _tween: Tween


func _ready() -> void:
	visible = false
	Events.player_died.connect(hide_now)


func is_showing() -> bool:
	return visible


## Shows `text` for `duration` seconds, then fades it out; a new call restarts the clock.
func show_text(text: String) -> void:
	_kill_tween()
	_text.text = text
	_box.modulate.a = 1.0
	visible = true
	_tween = create_tween()
	_tween.tween_interval(duration)
	_tween.tween_property(_box, ^"modulate:a", 0.0, fade_time)
	_tween.tween_callback(hide_now)


func hide_now() -> void:
	_kill_tween()
	visible = false


func _kill_tween() -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
	_tween = null
