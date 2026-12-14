extends BugState
## Goes to a spot worth checking (a sound, a half-seen target, the place the player was last
## seen), looks left and right there for look_time, then returns to its route.
## data: "position" (Vector3, required), "speed" (m/s, optional; patrol speed if missing).
## A new sound or more suspicion on the way moves the spot; a blocked way gives up (Return);
## a noticed target is chased.

var _spot: Vector3
var _speed: float
var _looking: bool = false
var _look_left: float = 0.0
var _base_yaw: float = 0.0


func enter(_previous: StringName, data: Dictionary) -> void:
	listen(bug.navigation.arrived, _look_around)
	listen(bug.navigation.path_not_found, _give_up)
	listen(bug.navigation.stuck, _give_up)
	listen_for_target()
	listen(bug.perception.noise_heard, _on_noise)
	listen(bug.perception.suspicion_changed, _on_suspicion)
	listen(bug.alarm.alarm_received, _on_alarm)
	_speed = data.get("speed", bug.patrol_speed())
	_go(data.get("position", bug.global_position))


func exit() -> void:
	super()
	bug.navigation.stop()


func physics_update(delta: float) -> void:
	if not _looking:
		return
	_look_left -= delta
	if _look_left <= 0.0:
		request(&"Return")
		return
	# One slow sweep: to the left, to the right, back to the middle.
	var t := 1.0 - _look_left / bug.look_time
	bug.turn_to_yaw(_base_yaw + sin(t * TAU) * deg_to_rad(bug.look_angle_deg), delta)


func _go(spot: Vector3) -> void:
	_spot = spot
	_looking = false
	bug.navigation.go_to(_spot, _speed)


func _look_around() -> void:
	_looking = true
	_look_left = bug.look_time
	_base_yaw = bug.rotation.y


func _give_up() -> void:
	request(&"Return")


func _on_noise(noise_position: Vector3, _source: Node3D) -> void:
	_go(noise_position)


## An alarm while searching moves the spot there, at chase speed (5.3).
func _on_alarm(target_position: Vector3, _from: EnemyAlarm) -> void:
	_speed = bug.chase_speed()
	_go(target_position)


## Seeing the target again while searching moves the spot to where it is seen.
func _on_suspicion(value: float) -> void:
	if value >= bug.investigate_suspicion and bug.perception.can_see_target:
		_go(bug.perception.last_seen_position)
