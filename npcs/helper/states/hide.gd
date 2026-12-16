extends HelperState
## Hide: runs to the best hiding place (HideSpotFinder) when an enemy is close (x, 15 Dec).
## Picks a new place if an enemy gets close to the chosen one. Once there it turns to watch
## the nearest known enemy. When the fight is over (not alert) it goes back to following.
## Safe in its place with a clear shot at the player's target, it helps (Assist) and comes
## back to the same place ("resume").

## Seconds between checks whether the chosen place is still safe.
@export var recheck_interval: float = 0.8
## How fast it turns to watch the enemy from its hiding place.
@export var watch_turn_speed: float = 6.0

var _spot: Vector3
var _recheck_left: float = 0.0


func enter(_previous: StringName, data: Dictionary) -> void:
	listen(helper.threat_sense.alert_changed, _on_alert_changed)
	if data.get("resume", false):
		_recheck_left = 0.0
		helper.navigation.go_to(_spot, helper.run_speed)
	else:
		_pick_spot()


func physics_update(delta: float) -> void:
	var enemy := helper.threat_sense.nearest_threat()
	if enemy and helper.navigation.has_arrived():
		_watch(helper.threat_sense.last_seen_position(enemy), delta)
	if helper.navigation.has_arrived() and not helper.threat_sense.in_danger \
			and helper.assist.shootable_target():
		request(&"Assist")
		return
	_recheck_left -= delta
	if _recheck_left > 0.0:
		return
	_recheck_left = recheck_interval
	var threats := helper.threat_sense.known_threats
	# The place is no good any more: an enemy stands near it, or can see it while close.
	if enemy and _flat_distance(helper.threat_sense.last_seen_position(enemy), _spot) \
			< helper.threat_sense.danger_radius:
		_pick_spot()
	elif helper.navigation.has_arrived() and helper.threat_sense.in_danger \
			and not helper.hide_finder.is_hidden(_spot, threats):
		_pick_spot()


func exit() -> void:
	super()
	helper.navigation.stop()


func _pick_spot() -> void:
	_recheck_left = recheck_interval
	_spot = helper.hide_finder.find(helper.global_position, helper.threat_sense.known_threats)
	helper.navigation.go_to(_spot, helper.run_speed)


func _on_alert_changed(alert: bool) -> void:
	if not alert:
		request(&"Follow")


## Turns the body to face a point (it peeks at the enemy, so its eyes keep it in sight).
func _watch(point: Vector3, delta: float) -> void:
	var to := point - helper.global_position
	if Vector2(to.x, to.z).length() < 0.1:
		return
	var yaw := atan2(-to.x, -to.z)
	helper.rotation.y = lerp_angle(helper.rotation.y, yaw, clampf(watch_turn_speed * delta, 0.0, 1.0))


func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
