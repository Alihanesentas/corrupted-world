extends GuideState
## Greet: the player is near. Turns to them and waves once (the greet clip, then idle).
## Coming back from Teach it does not wave again. Talking → Teach; the player leaving → Idle.


func enter(previous: StringName, _data: Dictionary) -> void:
	if previous == &"Teach":
		guide.play(guide.idle_clip)
	else:
		guide.play_once(guide.greet_clip, guide.idle_clip)
	listen(guide.talked, func() -> void: request(&"Teach"))


func physics_update(delta: float) -> void:
	if not guide.is_player_near():
		request(&"Idle")
		return
	guide.turn_toward(guide.player.global_position, delta)
