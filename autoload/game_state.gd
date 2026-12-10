extends Node
## Central game state. Stage 0 stub: holds the current phase and announces
## changes. Scene transitions and menus are added in stage 8.
## The enum is called Phase, not State, because State is the global FSM class.

enum Phase { MENU, INTRO, PLAYING, PAUSED, GAME_OVER, VICTORY }

signal state_changed(previous: Phase, current: Phase)

var current: Phase = Phase.PLAYING


func change_state(next: Phase) -> void:
	if next == current:
		return
	var previous := current
	current = next
	state_changed.emit(previous, current)
