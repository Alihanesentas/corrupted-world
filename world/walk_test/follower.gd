class_name WalkTestFollower
extends CharacterBody3D
## Walk test stand-in chaser for EnemyNavigation (5.2): the repair action (F) switches following
## the player on and off, and its path on the walk map is drawn. Not the Bug (5.4).

@export var target: Node3D
@export var follow_speed: float = 3.5
## Stops this close to the target instead of walking into it (metres).
@export var stop_distance: float = 1.5
## Seconds between new go_to calls while following.
@export var repath_interval: float = 0.2

@onready var walker: EnemyNavigation = $EnemyNavigation

var following: bool = false
## Last thing that happened, for the walk test's info label.
var last_event: String = "off (F to follow)"

var _repath_timer: float = 0.0


func _ready() -> void:
	walker.arrived.connect(func() -> void: last_event = "arrived")
	walker.path_not_found.connect(func() -> void: last_event = "no path")
	walker.stuck.connect(func() -> void: last_event = "stuck")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("repair"):
		following = not following
		last_event = "following" if following else "off (F to follow)"
		_repath_timer = 0.0
		if not following:
			walker.stop()


func _physics_process(delta: float) -> void:
	if not following or target == null:
		return
	# Close enough: stop at once, checked every frame so it does not walk into the player.
	if global_position.distance_to(target.global_position) < stop_distance:
		if walker.is_moving():
			walker.stop()
		return
	_repath_timer -= delta
	if _repath_timer > 0.0 and walker.is_moving():
		return
	_repath_timer = repath_interval
	walker.go_to(target.global_position, follow_speed)
