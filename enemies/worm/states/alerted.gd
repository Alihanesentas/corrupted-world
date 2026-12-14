extends WormState
## The moment of noticing: stands still facing the target for alert_time (a "!" shows), tells
## its swarm to close in and raises an alarm for the enemies nearby (Bugs too). Then Surround.
## The short pause gives the player a chance to react (y, 14 Dec).
## data: "position" (Vector3, optional): where the trouble is; the last seen spot if missing.

var _left: float = 0.0
var _spot: Vector3


func enter(_previous: StringName, data: Dictionary) -> void:
	worm.navigation.stop()
	_left = worm.alert_time
	_spot = data.get("position", worm.perception.last_seen_position)
	# The swarm first, so its Worms are already closing in when the alarm goes out.
	swarm.alert(_spot, worm.target())
	worm.alarm.raise(_spot)


func physics_update(delta: float) -> void:
	var target := worm.target()
	worm.face(target.global_position if target != null and worm.perception.can_see_target else _spot, delta)
	_left -= delta
	if _left <= 0.0:
		request(&"Surround")
