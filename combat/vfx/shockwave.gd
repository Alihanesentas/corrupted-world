class_name Shockwave
extends MeshInstance3D
## A flat glowing ring that grows out along the floor and fades, for finishers.
## Spawned by AttackEffects; frees itself.

@export var radius: float = 3.5
@export var grow_time: float = 0.35
@export var color: Color = Color(1.0, 0.85, 0.45)
## Loose props (physics_prop layer) inside the ring's reach are thrown outwards
## (decided 19 Dec 2026, x). The ring itself does no damage: the finisher's hitbox does.
@export var prop_impulse: float = 14.0
@export_flags_3d_physics var prop_mask: int = 256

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
	_throw_props.call_deferred()  # placed by the spawner after add_child


func _throw_props() -> void:
	if not is_inside_tree():
		return
	var query := PhysicsShapeQueryParameters3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = radius
	query.shape = sphere
	query.transform = Transform3D(Basis.IDENTITY, global_position)
	query.collision_mask = prop_mask
	for hit in get_world_3d().direct_space_state.intersect_shape(query, 16):
		var body := hit.collider as RigidBody3D
		if body == null:
			continue
		var away := body.global_position - global_position
		away.y = 0.0
		if away.length_squared() < 0.0001:
			away = Vector3.FORWARD
		var push := (away.normalized() + Vector3.UP * 0.5).normalized()
		# Stronger near the centre, a nudge at the edge.
		var falloff := 1.0 - clampf(away.length() / radius, 0.0, 1.0) * 0.6
		body.sleeping = false
		body.apply_central_impulse(push * prop_impulse * falloff)
