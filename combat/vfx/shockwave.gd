class_name Shockwave
extends MeshInstance3D
## A flat glowing ring that grows out along the floor and fades, for finishers.
## Spawned by AttackEffects; frees itself.

@export var radius: float = 3.5
@export var grow_time: float = 0.35
@export var color: Color = Color(1.0, 0.85, 0.45)

var _material := StandardMaterial3D.new()


func _ready() -> void:
	var ring := TorusMesh.new()
	ring.inner_radius = 0.9
	ring.outer_radius = 1.0
	ring.rings = 32
	ring.ring_segments = 6
	mesh = ring
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_material.albedo_color = color
	material_override = _material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	scale = Vector3(0.2, 0.15, 0.2)
	var tween := create_tween().set_parallel()
	tween.tween_property(self, "scale", Vector3(radius, 0.15, radius), grow_time) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(_material, "albedo_color:a", 0.0, grow_time)
	tween.chain().tween_callback(queue_free)
