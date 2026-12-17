extends BugState
## Runs after the noticed target at chase speed and bites when it is within reach and the
## cooldown is over (waiting face to face meanwhile). Losing sight sends it to the last seen
## spot at chase speed (Investigate, y 14 Dec); a target it cannot reach sends it home (Return).
## Starting a chase warns the enemies nearby (5.3); coming back from a bite does not, it is the
## same chase. The alarm carries where the target was last seen, not where it is now.
## Crowds (x, 17 Dec 2026): without a turn from the target's CombatDirector the Bug waits on
## the shared ring, circling (and now and then feinting); with a turn it runs in and bites.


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
	var distance := bug.flat_distance_to(target.global_position)
	if attack == null:
		bug.navigation.go_to(target.global_position, bug.chase_speed())
		return
	if bug.combat.has_turn():
		_go_bite(target, attack, distance, delta)
		return
	_wait_on_ring(target, delta)
	if bug.attack_cooldown_left <= 0.0 and distance <= bug.combat.engage_distance():
		bug.combat.try_attack()


## Its turn: runs at the target and bites once in reach.
func _go_bite(target: Node3D, attack: AttackData, distance: float, delta: float) -> void:
	if distance > attack.reach:
		bug.navigation.go_to(target.global_position, bug.chase_speed())
		return
	bug.navigation.stop()
	bug.face(target.global_position, delta)
	request(&"Attack")


## No turn: goes to its place on the ring, runs while far, circles when near.
func _wait_on_ring(target: Node3D, delta: float) -> void:
	var slot := bug.combat.slot()
	var away := bug.flat_distance_to(slot)
	if away <= bug.navigation.arrive_distance:
		bug.navigation.stop()
		bug.face(target.global_position, delta)
		return
	var near := away < bug.circle_distance and not bug.combat.is_feinting()
	bug.navigation.go_to(slot, bug.circle_speed if near else bug.chase_speed())


func _on_lost(last_seen_position: Vector3) -> void:
	request(&"Investigate", {"position": last_seen_position, "speed": bug.chase_speed()})


func _give_up() -> void:
	request(&"Return")
