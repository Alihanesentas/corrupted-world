extends BugState
## Walks back to the nearest patrol point after a chase or a search, then patrols again.
## If the way back is blocked or cannot be found, it patrols from where it stands: Patrol
## skips points it cannot reach, so the Bug keeps moving.


func enter(_previous: StringName, _data: Dictionary) -> void:
	listen(bug.navigation.arrived, _back_on_route)
	listen(bug.navigation.path_not_found, _back_on_route)
	listen(bug.navigation.stuck, _back_on_route)
	listen_for_trouble()
	bug.pick_nearest_patrol_point()
	bug.navigation.go_to(bug.patrol_target(), bug.patrol_speed())


func exit() -> void:
	super()
	bug.navigation.stop()


func physics_update(delta: float) -> void:
	check_reachable_target(delta)


func _back_on_route() -> void:
	request(&"Patrol")
