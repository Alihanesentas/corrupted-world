extends Node
## Central game state. Stage 0 stub: holds the current state and announces
## changes. Scene transitions and menus are added in stage 8.

enum State { MENU, INTRO, PLAYING, PAUSED, GAME_OVER, VICTORY }

signal state_changed(previous: State, current: State)

var current: State = State.PLAYING


func change_state(next: State) -> void:
	if next == current:
		return
	var previous := current
	current = next
	state_changed.emit(previous, current)
