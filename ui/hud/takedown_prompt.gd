class_name TakedownPrompt
extends Label
## The takedown prompt (4.14): "[E] TAKEDOWN" in the middle of the screen while
## a staggered enemy is in reach, with a bar that empties as the window runs
## out. Shown and hidden by Events.takedown_prompt; the bar runs on a tween, so
## nothing is polled. The key comes from the Input Map.

@export var cells: int = 16
@export var pulse_seconds: float = 0.18

## 0-1 share of the window left; the tween drives it and the text follows.
var left: float = 0.0:
	set(value):
		left = value
		_redraw()

var _key: String = "E"
var _tween: Tween


func _ready() -> void:
	visible = false
	_key = ControlsList.action_keys(&"interact").split("/")[0]
	Events.takedown_prompt.connect(_on_takedown_prompt)


func _on_takedown_prompt(target: TakedownTarget, real_seconds_left: float) -> void:
	if _tween:
		_tween.kill()
	if target == null or real_seconds_left <= 0.0:
		visible = false
		return
	visible = true
	scale = Vector2.ONE * 1.25
	_tween = create_tween().set_ignore_time_scale().set_parallel()
	_tween.tween_property(self, ^"scale", Vector2.ONE, pulse_seconds)
	_tween.tween_property(self, ^"left", 0.0, real_seconds_left).from(1.0)


func _redraw() -> void:
	var filled := int(ceil(left * cells))
	text = "[ %s ]  TAKEDOWN\n[%s%s]" % [_key, "#".repeat(filled), ".".repeat(cells - filled)]
