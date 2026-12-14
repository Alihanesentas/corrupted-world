extends WormState
## Walks with the swarm: to its own spot around the swarm's wander point, then waits for the
## others (WormSwarm picks the next point). While the swarm searches it runs and looks around
## at the spot. A spot it cannot reach counts as reached, so it never stands still for good.
## Noticing the target: Alerted. The swarm closing in: Surround. A sound or another enemy's
## alarm: the whole swarm searches there.

var _arrived: bool = false
var _look_time: float = 0.0
var _base_yaw: float = 0.0
var _reach_check_left: float = 0.0


func enter(_previous: StringName, _data: Dictionary) -> void:
	swarm.ring.leave(worm)
	swarm.start_wandering(worm)
	listen(worm.navigation.arrived, _on_arrived)
	listen(worm.navigation.path_not_found, _on_arrived)
	listen(worm.navigation.stuck, _on_arrived)
	listen(worm.perception.target_spotted, _on_spotted)
	listen(worm.perception.noise_heard, _on_noise)
	listen(worm.alarm.alarm_received, _on_alarm)
	listen(swarm.swarm_alerted, _on_swarm_alerted)
	listen(swarm.wander_moved, _on_moved)
	_reach_check_left = worm.reach_check_interval
	_walk()


func exit() -> void:
	super()
	swarm.stop_wandering(worm)
	worm.navigation.stop()


func physics_update(delta: float) -> void:
	# The swarm went to fight while this one was busy (back from a rest, say).
	if swarm.is_fighting and worm.target() != null:
		request(&"Surround")
		return
	_check_reachable_target(delta)
	if _arrived and swarm.is_searching:
		# One slow sweep left and right while the swarm looks around.
		_look_time += delta
		var t := _look_time / maxf(swarm.search_look_time, 0.01)
		worm.rotation.y = lerp_angle(worm.rotation.y, _base_yaw + sin(t * TAU) * deg_to_rad(60.0), clampf(worm.face_speed * delta, 0.0, 1.0))


func _walk() -> void:
	_arrived = false
	var speed := worm.run_speed() if swarm.is_searching else worm.wander_speed()
	worm.navigation.go_to(swarm.wander_spot(worm), speed)


func _on_arrived() -> void:
	if _arrived:
		return
	_arrived = true
	_look_time = 0.0
	_base_yaw = worm.rotation.y
	swarm.wander_arrived(worm)


func _on_moved(_point: Vector3) -> void:
	_walk()


## Only a target it can walk to starts a fight; one out of reach (past a closed gate) is
## left to the reach check below, so the swarm does not keep closing in on nothing.
func _on_spotted(target: Node3D) -> void:
	if worm.can_reach(target.global_position):
		request(&"Alerted")


func _on_swarm_alerted(_position: Vector3) -> void:
	request(&"Surround")


func _on_noise(noise_position: Vector3, _source: Node3D) -> void:
	swarm.search(noise_position)


func _on_alarm(target_position: Vector3, _from: EnemyAlarm) -> void:
	swarm.search(target_position)


## A target that is still noticed and seen but was out of reach (a ledge) is attacked again
## once a path leads to it. Checked every reach_check_interval, so the swarm does not flip.
func _check_reachable_target(delta: float) -> void:
	_reach_check_left -= delta
	if _reach_check_left > 0.0:
		return
	_reach_check_left = worm.reach_check_interval
	var target := worm.target()
	if target != null and worm.perception.is_alerted and worm.perception.can_see_target \
			and worm.can_reach(target.global_position):
		request(&"Alerted")
