class_name ScreenTag
extends Node3D
## A short text that pops over a body and floats up (x, 18 Dec 2026, SkillFx: Ping marks
## what it found). Like AttackTell's "!", it is a 2D label on its own CanvasLayer, placed
## with unproject_position, so the ASCII pass does not swallow it. Follows the body,
## real time, frees itself.

@export var layer: int = 15
@export var head_offset: float = 2.2
@export var rise: float = 0.6
@export var font_size: int = 28

var _target: Node3D
var _time: float = 0.0
var _length: float = 0.7
var _layer: CanvasLayer
var _label: Label


## Shows `text` over `target` for `seconds`. Call before adding the tag to the level.
func setup(target: Node3D, text: String, color: Color, seconds: float) -> void:
	_target = target
	_length = seconds
	_layer = CanvasLayer.new()
	_layer.layer = layer
	add_child(_layer)
	var settings := LabelSettings.new()
	settings.font_size = font_size
	settings.font_color = color
	settings.outline_size = 8
	settings.outline_color = Color.BLACK
	_label = Label.new()
	_label.text = text
	_label.label_settings = settings
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_label)


func _ready() -> void:
	top_level = true
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(_delta: float) -> void:
	_time += get_process_delta_time() / maxf(Engine.time_scale, 0.01)  # real time
	var k := clampf(_time / _length, 0.0, 1.0)
	if k >= 1.0 or _target == null or not is_instance_valid(_target):
		queue_free()
		return
	global_position = _target.global_position + Vector3.UP * (head_offset + rise * k)
	_label.modulate.a = 1.0 - k * k
	_label.scale = Vector2.ONE * lerpf(1.5, 1.0, minf(k * 4.0, 1.0))
	var camera := get_viewport().get_camera_3d()
	var on_screen := camera != null and not camera.is_position_behind(global_position)
	_label.visible = on_screen
	if on_screen:
		_label.pivot_offset = _label.size * 0.5
		_label.position = camera.unproject_position(global_position) - _label.size * 0.5
