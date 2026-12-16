class_name InteractPrompt
extends Node3D
## The interaction prompt (6.5): "[E] Use" over the focused Interactable. Drawn as a
## 2D label on its own CanvasLayer (over the ASCII pass, so it stays readable with
## it on) and placed with unproject_position at this node's point. Built the first
## time it shows; while hidden nothing runs per frame. The Interactable shows and
## hides it. To restyle one object, add this node under its Interactable by hand.

## Extra screen shift in pixels, applied after centring over the point.
@export var screen_offset: Vector2 = Vector2(0.0, -8.0)
## Canvas layer: above the enemy HP bars (15), below inventory (20), pause/victory (30), F1 (100).
@export var layer: int = 16
## Shown when the interact action has no key bound.
@export var key_fallback: String = "E"
## Null means the default theme font.
@export var font: Font
@export var font_size: int = 16
## Dark outline keeps the prompt readable over the ASCII view.
@export var outline_size: int = 6
@export var outline_color: Color = Color.BLACK
@export var color: Color = Color(1.0, 0.85, 0.35)

var _layer: CanvasLayer
var _label: Label


func _ready() -> void:
	set_process(false)


## Shows "[key] action_text" over this node's point.
func show_prompt(action_text: String) -> void:
	if _layer == null:
		_build()
	_label.text = "[%s] %s" % [_key_name(), action_text]
	_layer.visible = true
	_follow()
	set_process(true)


func hide_prompt() -> void:
	if _layer != null:
		_layer.visible = false
	set_process(false)


## True while shown (it may still be off screen behind the camera).
func is_shown() -> bool:
	return _layer != null and _layer.visible


func get_text() -> String:
	return _label.text if _label != null else ""


func get_canvas_layer() -> CanvasLayer:
	return _layer


## Only while shown: keep the label over the point on screen.
func _process(_delta: float) -> void:
	_follow()


## The layer and label are children of this node, so they go with the object.
func _build() -> void:
	_layer = CanvasLayer.new()
	_layer.name = "PromptLayer"
	_layer.layer = layer
	add_child(_layer)
	var settings := LabelSettings.new()
	settings.font = font
	settings.font_size = font_size
	settings.font_color = color
	settings.outline_size = outline_size
	settings.outline_color = outline_color
	_label = Label.new()
	_label.name = "Prompt"
	_label.label_settings = settings
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_label)


func _follow() -> void:
	var camera := get_viewport().get_camera_3d()
	var on_screen := camera != null and not camera.is_position_behind(global_position)
	_label.visible = on_screen
	if on_screen:
		var size := _label.get_minimum_size()
		_label.position = camera.unproject_position(global_position) - Vector2(size.x * 0.5, size.y) + screen_offset


## The first key bound to interact, as the takedown prompt reads it.
func _key_name() -> String:
	var keys := ControlsList.action_keys(&"interact").split("/")[0]
	return key_fallback if keys == "-" or keys.is_empty() else keys
