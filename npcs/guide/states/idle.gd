extends GuideState
## Idle: nobody around. Plays the idle clip and turns back to its starting facing.
## The player coming into the Sense sphere → Greet; talking to it (in reach) → Teach.


func enter(_previous: StringName, _data: Dictionary) -> void:
	guide.play(guide.idle_clip)
	listen(guide.talked, func() -> void: request(&"Teach"))


func physics_update(delta: float) -> void:
	if guide.is_player_near():
		request(&"Greet")
		return
	guide.turn_to_yaw(guide.home_yaw, delta)
