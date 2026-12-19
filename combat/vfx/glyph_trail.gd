class_name GlyphTrail
extends Node3D
## Streaks left behind a moving body (x, 18 Dec 2026, SkillFx: Cache Dash). For `time` game
## seconds it drops a thin glowing bar every `every` seconds where the body is, laid along
## the way it moves; each bar shrinks and fades. In ASCII the bars read as speed lines of
## glyphs. Lives in the level (top level), frees itself when the last bar is gone.

@export var color: Color = Color(0.45, 0.95, 1.0)
@export var every: float = 0.025
## Bar size: thickness and length along the move, in metres.
@export var bar_width: float = 0.14
@export var bar_length: float = 0.9
@export var fade_time: float = 0.35
## Random spread of the bars around the body (metres) and their height range.
@export var jitter: float = 0.35
@export var height: Vector2 = Vector2(0.3, 1.6)

var _target: Node3D
var _time_left: float = 0.0
var _next: float = 0.0
var _last: Vector3
var _material: StandardMaterial3D


## Follows `target` for `seconds`. Call before adding the trail to the level.
func setup(target: Node3D, seconds: float, tint: Color) -> void:
	_target = target
	_time_left = seconds
	color = tint
	_last = target.global_position


func _ready() -> void:
	top_level = true
	_material = StandardMaterial3D.new()
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_material.albedo_color = color


func _physics_process(delta: float) -> void:
	if _time_left <= 0.0:
		return
	_time_left -= delta
	_next -= delta
	if _target == null or not is_instance_valid(_target):
		_time_left = 0.0
	elif _next <= 0.0:
		_next = every
		_drop()
	if _time_left <= 0.0:
		get_tree().create_timer(fade_time + 0.05).timeout.connect(queue_free)


func _drop() -> void:
	var at := _target.global_position
	var move := at - _last
	_last = at
	move.y = 0.0
	if move.length_squared() < 0.0001:
		move = -_target.global_basis.z
	var bar := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(bar_width, bar_width, bar_length)
	bar.mesh = box
	bar.material_override = _material.duplicate()
	bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bar)
	var offset := Vector3(randf_range(-jitter, jitter), randf_range(height.x, height.y), randf_range(-jitter, jitter))
	bar.global_transform = Transform3D(Basis.looking_at(move.normalized()), at + offset)
	var tween := bar.create_tween().set_parallel()
	tween.tween_property(bar, "scale", Vector3(0.2, 0.2, 1.6), fade_time)
	tween.tween_property(bar.material_override, "albedo_color:a", 0.0, fade_time).from(color.a)
	tween.chain().tween_callback(bar.queue_free)


func is_running() -> bool:
	return _time_left > 0.0
