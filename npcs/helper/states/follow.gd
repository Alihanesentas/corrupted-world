extends HelperState
## Follow: stays a few metres behind the player. Waits while close, walks when the player gets
## away, runs when far behind, and jumps to the player when hopelessly far (respawn, doors).

## Seconds between two new paths while following; the player keeps moving, so refresh often.
@export var repath_interval: float = 0.25

var _repath_left: float = 0.0


func enter(_previous: StringName, _data: Dictionary) -> void:
	_repath_left = 0.0


func physics_update(delta: float) -> void:
	if helper.player == null:
		return
	var distance := helper.distance_to_player()
	if distance > helper.teleport_distance:
		helper.catch_up()
		return
	# Hysteresis: start at follow_start_distance, stop at follow_distance, so it does not
	# twitch on the spot when the player shuffles a little.
	var moving := helper.navigation.is_moving()
	if distance <= helper.follow_distance or (not moving and distance < helper.follow_start_distance):
		if moving:
			helper.navigation.stop()
		return
	_repath_left -= delta
	if _repath_left > 0.0 and moving:
		return
	_repath_left = repath_interval
	var speed := helper.run_speed if distance > helper.run_distance else helper.walk_speed
	helper.navigation.go_to(helper.follow_point(), speed)


func exit() -> void:
	super()
	helper.navigation.stop()
