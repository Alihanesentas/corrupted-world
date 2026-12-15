class_name ScreenFlash
extends ColorRect
## Red screen hit on takedown blows (4.14): a short flash on each blow, a
## strong one that fades slowly on the killing blow. Real time, so the slow
## motion does not stretch it.

@export var blow_amount: float = 0.35
@export var blow_seconds: float = 0.2
@export var kill_amount: float = 1.0
@export var kill_seconds: float = 0.7

var _material: ShaderMaterial
var _tween: Tween


func _ready() -> void:
	_material = material as ShaderMaterial
	_set_amount(0.0)
	Events.takedown_impact.connect(_on_takedown_impact)


func _on_takedown_impact(_position: Vector3, _strength: float, final: bool) -> void:
	if _tween:
		_tween.kill()
	var peak := kill_amount if final else blow_amount
	_tween = create_tween().set_ignore_time_scale()
	_tween.tween_method(_set_amount, peak, 0.0, kill_seconds if final else blow_seconds)


func _set_amount(value: float) -> void:
	_material.set_shader_parameter(&"amount", value)
	visible = value > 0.001
