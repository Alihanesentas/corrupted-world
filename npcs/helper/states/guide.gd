extends HelperState
## Guide: the player stood still for a while (Follow sends it here), so it walks a few metres
## ahead toward the current goal, waits when the player falls behind and goes on when the
## player comes closer (x, 15 Dec). The goal is the ObjectiveTracker's (12.19, x 18 Dec,
## H1a): an expert, a region's repair, the Core; when the goal moves on while it leads, it
## turns to the new one. With no tracker (test maps) it leads to the nearest open waypoint.
## Ends when the player reaches the goal or walks away elsewhere (Follow), when a fight starts (Follow, which helps or hides) or when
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

## Where it leads now: the tracker's goal or a waypoint.
var target: Node3D
## The waypoint when it leads to one (no tracker), else null.
var waypoint: GuideWaypoint
var _waiting: bool = false
var _repath_left: float = 0.0


func enter(_previous: StringName, _data: Dictionary) -> void:
	if not _pick_target():
		request(&"Follow")
		return
	_waiting = false
	listen(helper.threat_sense.danger_changed, _on_danger_changed)
	listen(helper.threat_sense.alert_changed, _on_alert_changed)


func physics_update(delta: float) -> void:
	if target == null:
		return
	# The goal moved on (expert done, region repaired): lead to the new one, or stop.
	if waypoint == null and helper.goal_target() != target and not _pick_target():
		request(&"Follow")
		return
	if not is_instance_valid(target) or (waypoint and waypoint.is_done) \
			or _flat(helper.player.global_position, target.global_position) <= arrive_radius:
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
	var at_goal := _flat(helper.global_position, target.global_position) <= stop_radius
	if _waiting or at_goal:
		if helper.navigation.is_moving():
			helper.navigation.stop()
		turn_toward(helper.player.global_position, turn_speed, delta)
		return
	_repath_left -= delta
	if _repath_left > 0.0 and helper.navigation.is_moving():
		return
	_repath_left = repath_interval
	helper.navigation.go_to(target.global_position, helper.walk_speed)


func exit() -> void:
	super()
	helper.navigation.stop()
	helper.guide_label.visible = false
	target = null
	waypoint = null


## Is it standing still to wait for the player? (for tests and the debug view)
func is_waiting() -> bool:
	return _waiting


## Picks where to lead and sets the label: the tracker's goal when there is a tracker (false
## when it has no goal or the player already stands at it), else the nearest open waypoint.
func _pick_target() -> bool:
	_repath_left = 0.0
	if helper.has_tracker():
		target = helper.goal_target()
		waypoint = null
		if target == null \
				or _flat(helper.player.global_position, target.global_position) <= arrive_radius:
			target = null
			return false
		helper.guide_label.text = "> " + helper.goal_text()
	else:
		waypoint = _nearest_open_waypoint()
		target = waypoint
		if waypoint == null:
			return false
		helper.guide_label.text = waypoint.label_text()
	helper.guide_label.visible = true
	return true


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


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
