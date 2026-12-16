extends HelperState
## Assist: a short shot at the enemy the player is fighting (x, 16 Dec). Follow and Hide come
## here when AssistTracker has a shootable target. It stands still, turns to aim for aim_time,
## checks the shot is still clear, fires a LagBolt and goes back to the state it came from.
## An enemy coming close while it aims sends it to Hide at once (no shot, no cooldown).

## Seconds it aims before the shot (the player can see it coming).
@export var aim_time: float = 0.4
@export var aim_turn_speed: float = 12.0
@export var bolt_scene: PackedScene = preload("res://npcs/helper/assist/lag_bolt.tscn")

var _target: Node3D
var _aim_left: float = 0.0
var _back_to: StringName = &"Follow"


func enter(previous: StringName, _data: Dictionary) -> void:
	_back_to = previous if previous != &"" else &"Follow"
	_target = helper.assist.shootable_target()
	_aim_left = aim_time
	helper.navigation.stop()
	listen(helper.threat_sense.danger_changed, _on_danger_changed)


func physics_update(delta: float) -> void:
	if _target == null or not is_instance_valid(_target):
		_go_back()
		return
	_turn_to(helper.assist.aim_point(), delta)
	_aim_left -= delta
	if _aim_left > 0.0:
		return
	# The target may have walked behind a wall while it aimed.
	if helper.assist.shootable_target() == _target:
		LagBolt.fire(bolt_scene, helper.get_parent(), helper.assist.global_position, _target)
		helper.assist.start_cooldown()
	_go_back()


func exit() -> void:
	super()
	_target = null


func _go_back() -> void:
	request(_back_to, {"resume": true})


func _on_danger_changed(in_danger: bool) -> void:
	if in_danger:
		request(&"Hide")


func _turn_to(point: Vector3, delta: float) -> void:
	var to := point - helper.global_position
	if Vector2(to.x, to.z).length() < 0.1:
		return
	var yaw := atan2(-to.x, -to.z)
	helper.rotation.y = lerp_angle(helper.rotation.y, yaw, clampf(aim_turn_speed * delta, 0.0, 1.0))
