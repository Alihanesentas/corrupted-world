extends Node
## Central game state: which phase the game is in, pausing, and moving between
## scenes. Stage 3.2 skeleton; menus, intro and end screens are wired in stage 8.
## The enum is called Phase, not State, because State is the global FSM class.

enum Phase { MENU, INTRO, PLAYING, PAUSED, GAME_OVER, VICTORY }

signal state_changed(previous: Phase, current: Phase)
## Emitted right before the current scene is replaced (fade, music change).
signal scene_change_started(path: String)

## Real seconds between the player's death and the respawn (stops while paused).
const RESPAWN_DELAY: float = 2.5

## Last checkpoint the player touched in this scene (4.9). Cleared on scene change.
var respawn_transform: Transform3D
var has_respawn_point: bool = false
var checkpoint_id: StringName = &""

## Starts in PLAYING so scenes run with F6 work before the menu exists.
var current: Phase = Phase.PLAYING
var _phase_before_pause: Phase = Phase.PLAYING


func _ready() -> void:
	# Keep reacting to input while the tree is paused, or the game could not unpause.
	process_mode = Node.PROCESS_MODE_ALWAYS
	Events.boss_defeated.connect(_on_boss_defeated)
	Events.checkpoint_reached.connect(_on_checkpoint_reached)
	Events.player_died.connect(_on_player_died)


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
	clear_respawn_point()
	# Deferred: the old scene may be the one calling us, mid-frame.
	get_tree().change_scene_to_file.call_deferred(path)
	change_state(next)
	return true


func clear_respawn_point() -> void:
	has_respawn_point = false
	checkpoint_id = &""


func _on_checkpoint_reached(id: StringName, spawn: Transform3D) -> void:
	checkpoint_id = id
	respawn_transform = spawn
	has_respawn_point = true


## Decided 11 Dec 2026 (x): no game over; the player comes back after a short wait.
func _on_player_died() -> void:
	var scene := get_tree().current_scene
	await get_tree().create_timer(RESPAWN_DELAY, false, false, true).timeout
	if get_tree().current_scene == scene:  # not if the level changed meanwhile
		Events.respawn_requested.emit()


func _on_boss_defeated() -> void:
	# Decided 10 Dec 2026: killing the boss ends the game.
	change_state(Phase.VICTORY)
