extends BugState
## Runs after the noticed target at chase speed and bites when it is within reach and the
## cooldown is over (waiting face to face meanwhile). Losing sight sends it to the last seen
## spot at chase speed (Investigate, y 14 Dec); a target it cannot reach sends it home (Return).
## Starting a chase warns the enemies nearby (5.3); coming back from a bite does not, it is the
## same chase. The alarm carries where the target was last seen, not where it is now.


func enter(previous: StringName, _data: Dictionary) -> void:
	if previous != &"Attack":
		bug.alarm.raise(bug.perception.last_seen_position)
	listen(bug.perception.target_lost, _on_lost)
	listen(bug.navigation.path_not_found, _give_up)
	listen(bug.navigation.stuck, _give_up)


func exit() -> void:
	super()
	bug.navigation.stop()


func physics_update(delta: float) -> void:
	var target := bug.target()
	if target == null:
		request(&"Return")
		return
	var attack := bug.attack()
	var in_reach := attack != null and bug.flat_distance_to(target.global_position) <= attack.reach
	if not in_reach:
		bug.navigation.go_to(target.global_position, bug.chase_speed())
		return
	bug.navigation.stop()
	bug.face(target.global_position, delta)
	if bug.attack_cooldown_left <= 0.0:
		request(&"Attack")


func _on_lost(last_seen_position: Vector3) -> void:
	request(&"Investigate", {"position": last_seen_position, "speed": bug.chase_speed()})


func _give_up() -> void:
	request(&"Return")
