class_name GlyphShatter
extends Node3D
## A body breaking apart (takedown kill, 4.14): box chunks with real physics
## fly out along the blow and bounce on the floor, most of them blood red, and
## a pool of blood spreads where it stood. The ASCII pass draws the chunks as
## glyphs. Frees itself when the pool has faded.

@export var pieces: int = 18
## Edge length range of one chunk, in metres.
@export var piece_size: Vector2 = Vector2(0.08, 0.26)
## Speed along the blow and upward, in m/s (each chunk gets a random share).
@export var speed: float = 6.0
@export var lift: float = 4.5
## Random spin, in rad/s.
@export var spin: float = 14.0
## Seconds before the chunks shrink away.
@export var piece_time: float = 3.0
@export var body_color: Color = Color(0.85, 0.3, 0.35)
@export var blood_color: Color = Color(0.96, 0.22, 0.2)
## Share of chunks that are blood instead of body.
@export_range(0.0, 1.0) var blood_share: float = 0.65
## Collision mask of the chunks and the floor ray (world = 1).
@export_flags_3d_physics var floor_mask: int = 1

@export_group("Pool")
@export var pool_radius: float = 1.5
## Seconds the pool takes to spread, stays, and fades.
@export var pool_grow: float = 1.2
@export var pool_time: float = 12.0

var _size := Vector3.ONE
var _direction := Vector3.FORWARD


## Call before adding it to the level: centre and size of the body (world
## space), the blow's direction, and the chunk count and colour.
func setup(centre: Vector3, size: Vector3, direction: Vector3, count: int, color: Color) -> void:
	position = centre
	_size = size
	var flat := Vector3(direction.x, 0.0, direction.z)
	_direction = flat.normalized() if flat.length_squared() > 0.0001 else Vector3.FORWARD
	pieces = count
	body_color = color


func _ready() -> void:
	for i in pieces:
		_add_piece(i)
	_spawn_pool.call_deferred()  # the floor ray needs the physics space
	get_tree().create_timer(maxf(piece_time + 0.5, pool_grow + pool_time) + 0.2).timeout.connect(queue_free)


func _add_piece(i: int) -> void:
	var body := RigidBody3D.new()
	body.collision_layer = 0  # nothing bumps into chunks, they only land on the world
	body.collision_mask = floor_mask
	body.mass = 0.3
	var edge := randf_range(piece_size.x, piece_size.y)
	var box := BoxShape3D.new()
	box.size = Vector3.ONE * edge
	var shape := CollisionShape3D.new()
	shape.shape = box
	body.add_child(shape)
	var mesh := MeshInstance3D.new()
	var cube := BoxMesh.new()
	cube.size = box.size
	cube.material = _material(blood_color if i < pieces * blood_share else body_color)
	mesh.mesh = cube
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(mesh)
	add_child(body)
	# Spread through the body's volume, thrown along the blow with some scatter.
	body.position = Vector3(randf_range(-0.5, 0.5) * _size.x, randf_range(-0.5, 0.5) * _size.y,
		randf_range(-0.5, 0.5) * _size.z)
	var scatter := Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0)) * 0.6
	body.linear_velocity = (_direction + scatter).normalized() * speed * randf_range(0.4, 1.0) \
		+ Vector3.UP * lift * randf_range(0.3, 1.0)
	body.angular_velocity = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * spin
	var tween := body.create_tween()
	tween.tween_interval(piece_time * randf_range(0.7, 1.0))
	tween.tween_property(body, "scale", Vector3.ONE * 0.01, 0.5)
	tween.tween_callback(body.queue_free)


## A flat disc of blood that spreads on the floor under the body, then fades.
func _spawn_pool() -> void:
	var from := global_position + Vector3.UP * 0.5
	var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 4.0, floor_mask)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return
	var pool := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = pool_radius
	disc.bottom_radius = pool_radius
	disc.height = 0.01
	disc.radial_segments = 20
	var material := _material(blood_color)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	disc.material = material
	pool.mesh = disc
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pool)
	pool.global_position = hit.position + Vector3.UP * 0.015
	pool.scale = Vector3(0.05, 1.0, 0.05)
	var tween := pool.create_tween()
	tween.tween_property(pool, "scale", Vector3(1.0, 1.0, randf_range(0.6, 0.9)), pool_grow) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_interval(pool_time * 0.7)
	tween.tween_property(material, "albedo_color:a", 0.0, pool_time * 0.3)


func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.emission_enabled = true
	material.emission = color * 0.5
	return material
