extends WormState
## Runs to its place in the ring around the target (shared out by the swarm), stands there
## facing it and asks for a turn to bite once its own cooldown is over. Low HP: Retreat.
## Nobody in the ring sees the target any more, or it cannot be reached: the swarm searches
## (Wander). A blocked place with a reachable target: walks straight at the target for a while.
## Crowds (x, 17 Dec 2026): the place comes from the target's CombatDirector (one ring shared
## by every swarm and Bug, turning and feinting), and a bite needs a turn from the director
## as well as the swarm's own turn (still one biter per swarm, y 14 Dec).

var _direct_left: float = 0.0


func enter(_previous: StringName, _data: Dictionary) -> void:
	swarm.ring.enter(worm)
	listen(worm.perception.target_lost, _on_lost)
	listen(worm.navigation.path_not_found, _on_blocked)
	listen(worm.navigation.stuck, _on_blocked)
	listen(swarm.swarm_searching, _on_search)
	_direct_left = 0.0


func exit() -> void:
	super()
	worm.navigation.stop()


func physics_update(delta: float) -> void:
	if worm.should_retreat():
		request(&"Retreat")
		return
	var target := worm.target()
	if not swarm.is_fighting or target == null:
		request(&"Wander")
		return
	_direct_left -= delta
	var goal := target.global_position if _direct_left > 0.0 else worm.combat.slot()
	if _direct_left > 0.0 or worm.flat_distance_to(goal) > worm.place_tolerance:
		worm.navigation.go_to(goal, worm.run_speed())
	else:
		worm.navigation.stop()
		worm.face(target.global_position, delta)
	var near := worm.flat_distance_to(target.global_position) <= worm.combat.engage_distance()
	if near and worm.attack_cooldown_left <= 0.0 and worm.combat.can_attack() \
			and swarm.ring.try_take_attack(worm):
		worm.combat.try_attack()
		request(&"Attack")


func _on_lost(last_seen_position: Vector3) -> void:
	swarm.report_lost(last_seen_position)


func _on_blocked() -> void:
	var target := worm.target()
	if target != null and worm.can_reach(target.global_position):
		_direct_left = worm.direct_time
	else:
		swarm.search(worm.perception.last_seen_position)


func _on_search(_position: Vector3) -> void:
	request(&"Wander")
