class_name DataExplosion
extends Node3D
## A killed enemy blows up (x, 16 Dec 2026: "more chaos"): a white-hot flash, a light pop,
## a ring along the floor, a spray of sparks, and a real blast. The blast is a Hitbox on
## the player's hitbox layer for a moment, so enemies nearby take damage through the normal
## Hurtbox path; one that dies blows up too (CombatChaos), which chains through a crowd.
## Loose props in reach are thrown. Builds itself in code and frees itself.

const SHOCKWAVE := preload("res://combat/vfx/shockwave.tscn")

## Blast radius in metres (damage and props).
@export var radius: float = 3.5
## Damage to every enemy in the blast. Low, so a chain needs worn-down enemies.
@export var damage: int = 12
@export var knockback: float = 9.0
## Impulse for loose props (physics_prop layer).
@export var prop_impulse: float = 6.0
## Layer the blast hits on: player_hitbox (5) = enemies' hurtboxes see it.
@export_flags_3d_physics var hit_layer: int = 16
@export_flags_3d_physics var prop_mask: int = 256
@export var core_color: Color = Color(1.0, 0.9, 0.7)
@export var edge_color: Color = Color(1.0, 0.1, 0.35)
## Seconds the whole effect lasts before it frees itself.
@export var lifetime: float = 1.2

var _scale: float = 1.0


## Call before adding it to the level: centre (world space) and size (1 = normal kill).
func setup(centre: Vector3, size: float) -> void:
	position = centre
	_scale = size


func _ready() -> void:
	_add_flash()
	_add_light()
	_add_ring()
	_add_sparks()
	_blast.call_deferred()  # the hitbox and the prop query need the physics space
	get_tree().create_timer(lifetime).timeout.connect(queue_free)


func _add_flash() -> void:
	for layer in 2:
		var ball := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.5
		sphere.height = 1.0
		ball.mesh = sphere
		var material := _glow(core_color if layer == 0 else edge_color)
		ball.material_override = material
		ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(ball)
		var size := radius * _scale * (0.6 if layer == 0 else 1.0)
		var time := 0.15 if layer == 0 else 0.35
		ball.scale = Vector3.ONE * 0.2
		var tween := ball.create_tween().set_parallel()
		tween.tween_property(ball, "scale", Vector3.ONE * size, time) \
			.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tween.tween_property(material, "albedo_color:a", 0.0, time).set_delay(time * 0.3)


func _add_light() -> void:
	var light := OmniLight3D.new()
	light.light_color = core_color.lerp(edge_color, 0.4)
	light.omni_range = radius * 2.5
	light.light_energy = 8.0 * _scale
	light.position.y = 0.8
	add_child(light)
	light.create_tween().tween_property(light, "light_energy", 0.0, 0.3)


func _add_ring() -> void:
	var ring := SHOCKWAVE.instantiate() as Shockwave
	ring.radius = radius * _scale
	ring.color = edge_color
	ring.position.y = -0.4
	add_child(ring)


func _add_sparks() -> void:
	var sparks := CPUParticles3D.new()
	sparks.one_shot = true
	sparks.explosiveness = 1.0
	sparks.amount = int(70 * _scale)
	sparks.lifetime = 0.8
	sparks.direction = Vector3.UP
	sparks.spread = 180.0
	sparks.initial_velocity_min = 5.0 * _scale
	sparks.initial_velocity_max = 14.0 * _scale
	sparks.gravity = Vector3(0, -14, 0)
	sparks.damping_min = 2.0
	sparks.damping_max = 4.0
	sparks.scale_amount_min = 0.5
	sparks.scale_amount_max = 1.4
	var box := BoxMesh.new()
	box.size = Vector3.ONE * 0.12
	box.material = _glow(Color.WHITE)
	(box.material as StandardMaterial3D).vertex_color_use_as_albedo = true
	sparks.mesh = box
	var ramp := Gradient.new()
	ramp.set_color(0, core_color)
	ramp.set_color(1, Color(edge_color, 0.0))
	sparks.color_ramp = ramp
	add_child(sparks)
	sparks.emitting = true


## The damaging part: a sphere Hitbox switched on for a moment, then props thrown.
func _blast() -> void:
	var hitbox := Hitbox.new()
	hitbox.collision_layer = hit_layer
	hitbox.collision_mask = 0
	hitbox.damage = damage
	hitbox.knockback = knockback
	hitbox.hit_stop = 0.02
	hitbox.shake = 0.25
	hitbox.active_on_start = true
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = radius * _scale
	shape.shape = sphere
	hitbox.add_child(shape)
	add_child(hitbox)
	get_tree().create_timer(0.12).timeout.connect(hitbox.set_active.bind(false))
	_throw_props()


func _throw_props() -> void:
	var query := PhysicsShapeQueryParameters3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = radius * _scale
	query.shape = sphere
	query.transform = global_transform
	query.collision_mask = prop_mask
	for hit in get_world_3d().direct_space_state.intersect_shape(query, 16):
		var body := hit.collider as RigidBody3D
		if body == null:
			continue
		var away := body.global_position - global_position
		var push := (away.normalized() + Vector3.UP * 0.6).normalized()
		body.apply_central_impulse(push * prop_impulse * _scale)


func _glow(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.albedo_color = color
	return material
