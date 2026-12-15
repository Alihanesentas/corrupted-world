class_name PropPusher
extends Node
## Lets the player push RigidBody3D props (4.8, physics_prop layer 9). A
## CharacterBody3D stops at a rigid body like at a wall, so after the player's
## move this looks at what it touched and, while the player walks into a prop,
## gives the prop speed away from the player. Heavier props go slower.
## Must sit after StateMachine in the scene, so the slide collisions are this frame's.

@export var player: Player
## How heavy a prop the player pushes at full speed, in kg. A prop of twice this
## mass moves at half speed.
@export var strength: float = 40.0
## Fastest a pushed prop moves, m/s (player top speed is 4.5).
@export var max_push_speed: float = 2.5
## How straight the player must walk into the prop (cosine; 0.3 ≈ within 70°).
@export_range(0.0, 1.0) var min_alignment: float = 0.3


func _physics_process(_delta: float) -> void:
	var wish := player.input_direction()
	if wish == Vector3.ZERO:
		return
	var pushed: Array[RigidBody3D] = []
	for i in player.get_slide_collision_count():
		var hit := player.get_slide_collision(i)
		var prop := hit.get_collider() as RigidBody3D
		if prop == null or pushed.has(prop) or prop.freeze:
			continue
		var away := -hit.get_normal()
		away.y = 0.0
		if away.length_squared() < 0.01:
			continue  # standing on it, not pushing it
		away = away.normalized()
		if wish.dot(away) < min_alignment:
			continue
		push(prop, away)
		pushed.append(prop)


## Brings the prop's speed along `direction` up to the push speed for its mass.
## Central impulse: blocks slide instead of tipping over.
func push(prop: RigidBody3D, direction: Vector3) -> void:
	var target := push_speed_for(prop.mass)
	var missing := target - prop.linear_velocity.dot(direction)
	if missing > 0.0:
		prop.apply_central_impulse(direction * missing * prop.mass)


func push_speed_for(mass: float) -> float:
	return minf(max_push_speed, max_push_speed * strength / maxf(mass, 0.001))
