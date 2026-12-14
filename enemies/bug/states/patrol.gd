extends BugState
## Walks the patrol points in order at patrol speed, standing patrol_wait at each.
## An unreachable or blocked point is skipped, so the Bug never stands still for good.

var _wait: float = 0.0


func enter(_previous: StringName, _data: Dictionary) -> void:
	listen(bug.navigation.arrived, _on_point_done)
	listen(bug.navigation.path_not_found, _on_point_done)
	listen(bug.navigation.stuck, _on_point_done)
	listen_for_trouble()
	_wait = 0.0
	_walk()


func exit() -> void:
	super()
	bug.navigation.stop()


func physics_update(delta: float) -> void:
	check_reachable_target(delta)
	if _wait > 0.0:
		_wait -= delta
		if _wait <= 0.0:
			_walk()


func _walk() -> void:
	# With no patrol points there is nothing to walk once it is home.
	if bug.patrol_points.is_empty() and bug.flat_distance_to(bug.patrol_target()) < bug.navigation.arrive_distance:
		return
	bug.navigation.go_to(bug.patrol_target(), bug.patrol_speed())


## Arrived, or the point cannot be reached: wait a moment, then the next point.
func _on_point_done() -> void:
	bug.advance_patrol()
	_wait = bug.patrol_wait
