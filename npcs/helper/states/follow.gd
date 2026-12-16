extends HelperState
## Follow: stays a few metres behind the player. Waits while close, walks when the player gets
## away, runs when far behind, and jumps to the player when hopelessly far (respawn, doors).
## An enemy close by (ThreatSense danger) sends it to Hide; a shot at the player's target
## (AssistTracker) sends it to Assist; a player standing still for guide_after seconds outside
## a fight sends it to Guide.

## Seconds between two new paths while following; the player keeps moving, so refresh often.
@export var repath_interval: float = 0.25
## Seconds the player must stand still before it starts leading the way (Guide).
@export var guide_after: float = 4.0
## The player counts as standing still below this speed (m/s).
@export var still_speed: float = 0.3

var _repath_left: float = 0.0
var _still_time: float = 0.0


func enter(_previous: StringName, _data: Dictionary) -> void:
	_repath_left = 0.0
	_still_time = 0.0
	listen(helper.threat_sense.danger_changed, _on_danger_changed)


func update(_delta: float) -> void:
	# Entered while an enemy was already close (e.g. back from Hide in a running fight).
	if helper.threat_sense.in_danger:
		request(&"Hide")
	elif helper.assist.shootable_target():
		request(&"Assist")


func physics_update(delta: float) -> void:
	if helper.player == null:
		return
	var distance := helper.distance_to_player()
	if distance > helper.teleport_distance:
		helper.catch_up()
		return
	_still_time = _still_time + delta if _player_still() else 0.0
	if _still_time >= guide_after and not helper.threat_sense.is_alert:
		request(&"Guide")
		return
	# Hysteresis: start at follow_start_distance, stop at follow_distance, so it does not
	# twitch on the spot when the player shuffles a little.
	var moving := helper.navigation.is_moving()
	if distance <= helper.follow_distance or (not moving and distance < helper.follow_start_distance):
		if moving:
			helper.navigation.stop()
		return
	_repath_left -= delta
	if _repath_left > 0.0 and moving:
		return
	_repath_left = repath_interval
	var speed := helper.run_speed if distance > helper.run_distance else helper.walk_speed
	helper.navigation.go_to(helper.follow_point(), speed)


func exit() -> void:
	super()
	helper.navigation.stop()


func _player_still() -> bool:
	var body := helper.player as CharacterBody3D
	return body == null or Vector2(body.velocity.x, body.velocity.z).length() < still_speed


func _on_danger_changed(in_danger: bool) -> void:
	if in_danger:
		request(&"Hide")
