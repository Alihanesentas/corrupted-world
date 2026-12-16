class_name VirusCastState
extends VirusState
## A move in three beats: wind-up (the boss swells and turns to its aim: the player's cue),
## the act itself once, then recovery (the player's window to hit back), then Chase.
## Subclasses set windup and recover in begin() and do the move in act().

var windup: float = 0.8
var recover: float = 0.5
var _time: float = 0.0
var _acted: bool = false


func enter(_previous: StringName, _data: Dictionary) -> void:
	boss.navigation.stop()
	_time = 0.0
	_acted = false
	begin()
	boss.telegraph(windup)


func physics_update(delta: float) -> void:
	_time += delta
	var target := boss.target()
	if target != null and not _acted:
		boss.face(aim_point(target), delta)
	if not _acted and _time >= windup:
		_acted = true
		act(target)
	if _time >= windup + recover:
		request(&"Chase")


## Sets windup, recover and the move's cooldown.
func begin() -> void:
	pass


func act(_target: Node3D) -> void:
	pass


func aim_point(target: Node3D) -> Vector3:
	return target.global_position
