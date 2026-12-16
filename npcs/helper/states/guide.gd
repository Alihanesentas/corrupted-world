extends HelperState
## Guide: the player stood still for a while (Follow sends it here), so it walks a few metres
## ahead toward the nearest open GuideWaypoint, waits when the player falls behind and goes
## on when the player comes closer (x, 15 Dec). Ends when the player reaches the goal or
## walks away elsewhere (Follow), when a fight starts (Follow, which helps or hides) or when
## an enemy comes close (Hide).

## The player is "there" this close to the waypoint; no guiding to a goal already this close.
@export var arrive_radius: float = 6.0
## It stops and waits once the player is this far behind...
@export var wait_distance: float = 6.0
## ...and goes on once the player is back within this.
@export var resume_distance: float = 3.5
## The player this far away went somewhere else: it gives up and follows.
@export var give_up_distance: float = 15.0
## It stops this close to the waypoint and waits for the player there.
@export var stop_radius: float = 1.5
@export var repath_interval: float = 0.4
@export var turn_speed: float = 6.0

var waypoint: GuideWaypoint
var _waiting: bool = false
var _repath_left: float = 0.0


func enter(_previous: StringName, _data: Dictionary) -> void:
	waypoint = _nearest_open_waypoint()
	if waypoint == null:
		request(&"Follow")
		return
	_waiting = false
	_repath_left = 0.0
	helper.guide_label.text = waypoint.label_text()
	helper.guide_label.visible = true
	listen(helper.threat_sense.danger_changed, _on_danger_changed)
	listen(helper.threat_sense.alert_changed, _on_alert_changed)


func physics_update(delta: float) -> void:
	if waypoint == null:
		return
	if not is_instance_valid(waypoint) or waypoint.is_done \
			or _flat(helper.player.global_position, waypoint.global_position) <= arrive_radius:
		request(&"Follow")
		return
	var lead := helper.distance_to_player()
	if lead > give_up_distance:
		request(&"Follow")
		return
	# Hysteresis: stop at wait_distance, go on at resume_distance.
	if _waiting and lead < resume_distance:
		_waiting = false
		_repath_left = 0.0
	elif not _waiting and lead > wait_distance:
		_waiting = true
		helper.navigation.stop()
	var at_goal := _flat(helper.global_position, waypoint.global_position) <= stop_radius
	if _waiting or at_goal:
		if helper.navigation.is_moving():
			helper.navigation.stop()
		_face(helper.player.global_position, delta)
		return
	_repath_left -= delta
	if _repath_left > 0.0 and helper.navigation.is_moving():
		return
	_repath_left = repath_interval
	helper.navigation.go_to(waypoint.global_position, helper.walk_speed)


func exit() -> void:
	super()
	helper.navigation.stop()
	helper.guide_label.visible = false
	waypoint = null


## Is it standing still to wait for the player? (for tests and the debug view)
func is_waiting() -> bool:
	return _waiting


## The open waypoint nearest the player, not counting ones the player already stands at.
## Read once on entering (not every frame).
func _nearest_open_waypoint() -> GuideWaypoint:
	var best: GuideWaypoint = null
	var best_distance := INF
	for node in helper.get_tree().get_nodes_in_group(&"guide_waypoint"):
		var point := node as GuideWaypoint
		if point == null or point.is_done:
			continue
		var d := _flat(helper.player.global_position, point.global_position)
		if d > arrive_radius and d < best_distance:
			best = point
			best_distance = d
	return best


func _on_danger_changed(in_danger: bool) -> void:
	if in_danger:
		request(&"Hide")


func _on_alert_changed(alert: bool) -> void:
	if alert:
		request(&"Follow")


func _face(point: Vector3, delta: float) -> void:
	var to := point - helper.global_position
	if Vector2(to.x, to.z).length() < 0.1:
		return
	var yaw := atan2(-to.x, -to.z)
	helper.rotation.y = lerp_angle(helper.rotation.y, yaw, clampf(turn_speed * delta, 0.0, 1.0))


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
