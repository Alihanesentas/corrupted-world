extends Node
## Autoload "DebugAI": the AI debug view's on/off state. The debug_ai action (F1) steps
## OFF -> LABELS -> FULL -> OFF and level_changed tells every listener; nothing polls it.

enum Level { OFF, LABELS, FULL }

signal level_changed(level: Level)

## Lets the key work in an exported game too (the demo may run from an export).
@export var allow_in_release: bool = true
## Canvas layer of the overlay: above the HUD. 2D, so the ASCII pass (3D only) leaves it readable.
@export var overlay_layer: int = 100

@export_group("FPS")
## Font, size, colour and outline of the FPS counter.
@export var fps_settings: LabelSettings
## Distance of the counter from the top-right corner, in pixels.
@export var fps_margin: Vector2 = Vector2(8.0, 8.0)
## Seconds between FPS updates; the text is not written every frame.
@export_range(0.1, 2.0, 0.05) var fps_interval: float = 0.5

var level: Level = Level.OFF

@onready var _overlay: CanvasLayer = $Overlay
## Parent of the head labels (EnemyDebug adds them here).
@onready var labels_root: Control = $Overlay/Labels
@onready var _fps: Label = $Overlay/Fps
@onready var _fps_timer: Timer = $Overlay/FpsTimer


func _ready() -> void:
	_overlay.layer = overlay_layer
	_fps.label_settings = fps_settings
	_fps.offset_right = -fps_margin.x
	_fps.offset_left = _fps.offset_right - 160.0
	_fps.offset_top = fps_margin.y
	_fps_timer.wait_time = fps_interval
	_fps_timer.timeout.connect(_show_fps)
	level_changed.connect(_on_level_changed)
	_on_level_changed(level)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("debug_ai"):
		cycle()
		get_viewport().set_input_as_handled()


## Next level, back to OFF after FULL.
func cycle() -> void:
	set_level((level + 1) % Level.size() as Level)


func set_level(new_level: Level) -> void:
	if not is_enabled() or new_level == level:
		return
	level = new_level
	level_changed.emit(level)


## False in a release export when allow_in_release is off.
func is_enabled() -> bool:
	return allow_in_release or OS.is_debug_build()


func shows_labels() -> bool:
	return level >= Level.LABELS


func shows_drawings() -> bool:
	return level == Level.FULL


## The overlay and its timer run only while the view is on.
func _on_level_changed(_level: Level) -> void:
	_overlay.visible = shows_labels()
	if shows_labels():
		_show_fps()
		_fps_timer.start()
	else:
		_fps_timer.stop()


func _show_fps() -> void:
	_fps.text = "FPS %d" % Engine.get_frames_per_second()
