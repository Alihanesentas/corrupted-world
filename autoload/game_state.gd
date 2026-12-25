extends Node
## Central game state: which phase the game is in, pausing, and moving between
## scenes. Stage 3.2 skeleton; menus, intro and end screens are wired in stage 8.
## The enum is called Phase, not State, because State is the global FSM class.

enum Phase { MENU, INTRO, PLAYING, PAUSED, GAME_OVER, VICTORY }

signal state_changed(previous: Phase, current: Phase)
## Emitted right before the current scene is replaced (fade, music change).
signal scene_change_started(path: String)

const MENU_SCENE: String = "res://ui/menus/main_menu.tscn"
const GAME_SCENE: String = "res://game/game.tscn"
## Optional (9.2, y): played between the menu and the game when the file exists.
const INTRO_SCENE: String = "res://intro/intro.tscn"

## Real seconds between the player's death and the respawn (stops while paused).
const RESPAWN_DELAY: float = 2.5
## Deaths a run can take: the last one ends in GAME_OVER (x and y, 25 Dec 2026).
const MAX_LIVES: int = 3

## Last checkpoint the player touched in this scene (4.9). Cleared on scene change.
var respawn_transform: Transform3D
var has_respawn_point: bool = false
var checkpoint_id: StringName = &""

## This run's numbers for the victory screen (8.3, decided 18 Dec 2026, x): real
## seconds spent in PLAYING (pauses, menus and slow motion do not count) and deaths.
## Zeroed when a new run starts from the menu or by restart.
var play_seconds: float = 0.0
var deaths: int = 0
## Lives left. Checkpoints heal HP but never give lives back.
var lives: int = MAX_LIVES
## Set by a new game from the menu: game.gd plays the intro cinematic once, then clears it.
## A continued save and scenes run with F6 start without it.
var pending_intro: bool = false

## Starts in PLAYING so scenes run with F6 work before the menu exists.
var current: Phase = Phase.PLAYING
var _phase_before_pause: Phase = Phase.PLAYING


func _ready() -> void:
	# Keep reacting to input while the tree is paused, or the game could not unpause.
	process_mode = Node.PROCESS_MODE_ALWAYS
	Events.boss_defeated.connect(_on_boss_defeated)
	Events.checkpoint_reached.connect(_on_checkpoint_reached)
	Events.player_died.connect(_on_player_died)


func _process(delta: float) -> void:
	if current == Phase.PLAYING and Engine.time_scale > 0.0:
		play_seconds += delta / Engine.time_scale


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		toggle_pause()


func change_state(next: Phase) -> void:
	if next == current:
		return
	var previous := current
	current = next
	get_tree().paused = next == Phase.PAUSED or next == Phase.GAME_OVER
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


## Menu "new process": the intro if there is one, otherwise straight into the game.
func start_game() -> void:
	reset_run_stats()
	if ResourceLoader.exists(INTRO_SCENE):
		change_scene(INTRO_SCENE, Phase.INTRO)
	else:
		pending_intro = true
		change_scene(GAME_SCENE, Phase.PLAYING)


## Menu "continue": straight into the game scene, which restores the checked-out commit
## (SaveRepo.restore_hash; SaveController puts it back).
func continue_game() -> void:
	reset_run_stats()
	change_scene(GAME_SCENE, Phase.PLAYING)


## The intro calls this when it ends (or is skipped).
func finish_intro() -> void:
	change_scene(GAME_SCENE, Phase.PLAYING)


## Starts the game scene again from the beginning (checkpoints are forgotten).
func restart_game() -> void:
	reset_run_stats()
	change_scene(GAME_SCENE, Phase.PLAYING)


## The game over screen's first button: all lives back, then the usual respawn. Regions,
## level and the rest of the run stay as they are.
func continue_from_checkpoint() -> void:
	set_lives(MAX_LIVES)
	change_state(Phase.PLAYING)
	Events.respawn_requested.emit()


func go_to_menu() -> void:
	change_scene(MENU_SCENE, Phase.MENU)


func quit_game() -> void:
	get_tree().quit()


func reset_run_stats() -> void:
	play_seconds = 0.0
	deaths = 0
	set_lives(MAX_LIVES)
	LearnedLog.clear()
	ClueBook.clear()
	PerkBook.clear()


## "12:05" (or "1:02:05" past an hour), for the victory screen.
static func format_duration(seconds: float) -> String:
	var total := int(seconds)
	var h := floori(total / 3600.0)
	var m := floori((total % 3600) / 60.0)
	var s := total % 60
	if h > 0:
		return "%d:%02d:%02d" % [h, m, s]
	return "%d:%02d" % [m, s]


func clear_respawn_point() -> void:
	has_respawn_point = false
	checkpoint_id = &""


func _on_checkpoint_reached(id: StringName, spawn: Transform3D) -> void:
	checkpoint_id = id
	respawn_transform = spawn
	has_respawn_point = true


func set_lives(value: int) -> void:
	lives = clampi(value, 0, MAX_LIVES)
	Events.lives_changed.emit(lives, MAX_LIVES)


## The player comes back after a short wait; the last life ends in GAME_OVER instead.
## Lives only count in scenes with a GameOverScreen, so test scenes respawn forever.
func _on_player_died() -> void:
	deaths += 1
	var lives_count := get_tree().get_first_node_in_group(&"game_over_screen") != null
	if lives_count:
		set_lives(lives - 1)
	var scene := get_tree().current_scene
	await get_tree().create_timer(RESPAWN_DELAY, false, false, true).timeout
	if get_tree().current_scene != scene:  # the level changed meanwhile
		return
	if lives_count and lives == 0 and current == Phase.PLAYING:
		change_state(Phase.GAME_OVER)
	else:
		Events.respawn_requested.emit()


func _on_boss_defeated() -> void:
	# Decided 10 Dec 2026: killing the boss ends the game. The outro cinematic (x, 19 Dec)
	# plays first when the scene has a CinematicDirector that will play it.
	var director := get_tree().get_first_node_in_group(&"cinematics") as CinematicDirector
	if director and director.wants(director.outro):
		change_state(Phase.INTRO)
		await director.play_outro()
	change_state(Phase.VICTORY)
