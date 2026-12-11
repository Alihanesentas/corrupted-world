extends Node
## Central game state: which phase the game is in, pausing, and moving between
## scenes. Stage 3.2 skeleton; menus, intro and end screens are wired in stage 8.
## The enum is called Phase, not State, because State is the global FSM class.

enum Phase { MENU, INTRO, PLAYING, PAUSED, GAME_OVER, VICTORY }

signal state_changed(previous: Phase, current: Phase)
## Emitted right before the current scene is replaced (fade, music change).
signal scene_change_started(path: String)

## Starts in PLAYING so scenes run with F6 work before the menu exists.
var current: Phase = Phase.PLAYING
var _phase_before_pause: Phase = Phase.PLAYING


func _ready() -> void:
	# Keep reacting to input while the tree is paused, or the game could not unpause.
	process_mode = Node.PROCESS_MODE_ALWAYS
	Events.boss_defeated.connect(_on_boss_defeated)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		toggle_pause()


func change_state(next: Phase) -> void:
	if next == current:
		return
	var previous := current
	current = next
	get_tree().paused = next == Phase.PAUSED
	state_changed.emit(previous, current)


## Pauses only from PLAYING (not in menus or end screens); unpauses back to it.
func toggle_pause() -> void:
	if current == Phase.PAUSED:
		change_state(_phase_before_pause)
	elif current == Phase.PLAYING:
		_phase_before_pause = current
		change_state(Phase.PAUSED)


## Replaces the current scene and enters the given phase. Returns false and
## changes nothing if the scene path does not exist.
func change_scene(path: String, next: Phase) -> bool:
	if not ResourceLoader.exists(path):
		push_error("GameState: no scene at %s" % path)
		return false
	scene_change_started.emit(path)
	# Deferred: the old scene may be the one calling us, mid-frame.
	get_tree().change_scene_to_file.call_deferred(path)
	change_state(next)
	return true


func _on_boss_defeated() -> void:
	# Decided 10 Dec 2026: killing the boss ends the game.
	change_state(Phase.VICTORY)
