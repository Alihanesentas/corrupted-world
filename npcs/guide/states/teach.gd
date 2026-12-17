extends GuideState
## Teach: runs the tutorial (TutorialRunner) while facing the player and playing the talk
## clip. Ends when the tutorial ends, or stops it when the player walks past leave_radius
## (skipping is allowed; talking again starts it over). Tells the rest of the game through
## Events.dialogue_started / dialogue_finished (npc id &"guide").

const NPC_ID := &"guide"


func enter(_previous: StringName, _data: Dictionary) -> void:
	guide.play(guide.talk_clip)
	listen(guide.runner.finished, _on_finished)
	Events.dialogue_started.emit(NPC_ID)
	guide.runner.start(guide.tutorial)


func physics_update(delta: float) -> void:
	if guide.player_distance() > guide.leave_radius:
		guide.runner.stop()  # → _on_finished → Idle
		return
	if guide.known_player:
		guide.turn_toward(guide.known_player.global_position, delta)


func exit() -> void:
	super()
	if guide.runner.is_running():
		guide.runner.stop()
	Events.dialogue_finished.emit(NPC_ID)


func _on_finished(_completed: bool) -> void:
	request(&"Greet" if guide.is_player_near() else &"Idle")
