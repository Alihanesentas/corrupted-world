extends WormState
## Low on HP (below retreat_health): leaves the ring, runs to the swarm's home and rests there
## for rest_time, slowly healing. Then back to the fight if the swarm is still fighting, else
## Wander. Only once per Worm (y, 14 Dec). No path or stuck on the way: it rests where it is,
## so it never stands frozen waiting to arrive.

var _resting: bool = false
var _rest_left: float = 0.0
## Healing below 1 HP waits here until it adds up to a whole point.
var _heal_store: float = 0.0


func enter(_previous: StringName, _data: Dictionary) -> void:
	worm.has_retreated = true
	swarm.ring.leave(worm)
	listen(worm.navigation.arrived, _rest)
	listen(worm.navigation.path_not_found, _rest)
	listen(worm.navigation.stuck, _rest)
	_resting = false
	_heal_store = 0.0
	worm.navigation.go_to(swarm.on_map(swarm.global_position), worm.run_speed())


func exit() -> void:
	super()
	worm.navigation.stop()


func physics_update(delta: float) -> void:
	if not _resting:
		return
	_heal_store += worm.rest_heal_per_second * delta
	if _heal_store >= 1.0:
		var whole := floori(_heal_store)
		_heal_store -= whole
		worm.health.heal(whole)
	_rest_left -= delta
	if _rest_left <= 0.0:
		request(&"Surround" if swarm.is_fighting and worm.target() != null else &"Wander")


func _rest() -> void:
	if _resting:
		return
	_resting = true
	_rest_left = worm.rest_time
	worm.navigation.stop()
