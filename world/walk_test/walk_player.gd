class_name WalkTestPlayer
extends CharacterBody3D
## Temporary capsule player for the walk test (task 1.11). Not the real player (task 4.1).
## Values come from the player table in docs/level-metrics.md.

@export var speed := 6.0            ## m/s, top speed
@export var jump_height := 1.2      ## m
@export var gravity := 19.6         ## m/s²
@export var max_slope_degrees := 40.0
@export var push_speed := 3.0       ## m/s a pushed rigid body (the block) is brought up to

var _jump_velocity := 0.0


func _ready() -> void:
	floor_max_angle = deg_to_rad(max_slope_degrees)
	# Speed needed to rise jump_height against gravity: v = sqrt(2 * g * h), about 6.9 m/s.
	_jump_velocity = sqrt(2.0 * gravity * jump_height)


func _physics_process(delta: float) -> void:
	# 1. Gravity pulls down while in the air.
	if not is_on_floor():
		velocity.y -= gravity * delta

	# 2. Jump only when standing on something.
	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = _jump_velocity

	# 3. WASD as a 2D vector. The camera never turns, so "forward" is always -Z (north on the map).
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	velocity.x = input.x * speed
	velocity.z = input.y * speed

	# 4. Godot moves the capsule, slides along walls and walks up slopes up to floor_max_angle.
	move_and_slide()

	# 5. Shove rigid bodies we bump into, so the block can be pushed against the Memory ledge.
	for i in get_slide_collision_count():
		var hit := get_slide_collision(i)
		var body := hit.get_collider() as RigidBody3D
		if body:
			var push := -hit.get_normal()
			push.y = 0.0
			push = push.normalized()
			# Top the body's speed along the push up to push_speed (impulse = mass * missing speed).
			var missing := push_speed - body.linear_velocity.dot(push)
			if missing > 0.0:
				body.apply_central_impulse(push * missing * body.mass)


## Slope of the surface under the capsule in degrees (0 in the air), for the info label.
func floor_angle_degrees() -> float:
	return rad_to_deg(get_floor_angle()) if is_on_floor() else 0.0
