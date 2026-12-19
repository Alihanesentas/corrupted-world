class_name RepairPanel
extends CanvasLayer
## The repair terminal's screen (7.1): a monitor and a keyboard in front of the game while the
## repair key is held. Opens on the hold's start, follows its fill, closes on a cancel (key let
## go, out of reach), on death and when the game leaves PLAYING (Esc pauses); after a finished
## repair it says so for complete_time seconds. The game keeps running behind it.
## Put it beside the terminal's HoldInteract.

signal opened
signal closed
## The task on the screen is done: the shell's `commit` passed, or (circuit mode opened on
## its own) the last circuit passed its test (12.1).
signal committed

## Empty: shell only (a terminal with no hold, like Network's PC case after its cables).
@export var hold: HoldInteract
## Source of the region shown on the screen.
@export var terminal: RepairTerminal
## Seconds "REPAIR COMPLETE" stays up before the panel closes.
@export_range(0.0, 5.0, 0.1) var complete_time: float = 1.0
## Bar colour at the start of the fill and when it is full (like the floor light).
@export var fill_start: Color = Color(0.92, 0.95, 0.9)
@export var fill_end: Color = Color(1.0, 0.82, 0.25)
## Screen text per region; the first one is used for a region that has none.
@export var region_lines: Array[TerminalLines] = []

@export_group("Power light")
@export var led_working: Color = Color(0.4, 1.0, 0.45)
@export var led_done: Color = Color(1.0, 0.82, 0.25)
## Seconds of one blink while the repair runs.
@export_range(0.1, 3.0, 0.05) var led_blink: float = 0.8

@onready var _music: MusicMute = $MusicMute
@onready var _bar: ProgressBar = %Bar
@onready var _status: Label = %Status
@onready var _time: Label = %Time
@onready var _led: Panel = %Led
@onready var _typing: TypingScreen = %Code
@onready var _shell: ShellScreen = %Shell
@onready var _circuit: CircuitScreen = %Circuit
@onready var _keyboard: KeyboardView = %Keyboard
@onready var _click: KeyClick = $KeyClick

var _fill_style: StyleBoxFlat
var _led_style: StyleBoxFlat
var _led_tween: Tween
## Bumped on every open and close, so an old "close after complete" timer does nothing.
var _session: int = 0
## Open with a shell the player types into (12.1) instead of the self-typing screen.
var _shell_mode: bool = false
## The circuit panel is on the screen (12.1): on its own, or from the shell's `circuit`.
var _circuit_mode: bool = false
## The circuit was opened from the shell, so leaving it goes back to the shell.
var _circuit_from_shell: bool = false


func _ready() -> void:
	visible = false
	_fill_style = _own_style(_bar, &"fill")
	_led_style = _own_style(_led, &"panel")
	if hold:
		hold.started.connect(open)
		hold.cancelled.connect(close)
		hold.completed.connect(_on_completed)
		hold.progress_changed.connect(_on_progress)
	Events.player_died.connect(_on_player_died)
	GameState.state_changed.connect(_on_state_changed)
	_typing.key_typed.connect(_keyboard.tap)
	_typing.key_typed.connect(_click.play)
	_shell.key_typed.connect(_keyboard.tap)
	_shell.key_typed.connect(_click.play)
	_shell.exited.connect(close)
	_shell.committed.connect(_on_committed)
	_shell.circuit_requested.connect(_on_circuit_requested)
	_circuit.key_typed.connect(_keyboard.tap)
	_circuit.key_typed.connect(_click.play)
	_circuit.exited.connect(_on_circuit_exited)
	_circuit.solved.connect(_on_circuit_solved)


func is_open() -> bool:
	return visible


func open() -> void:
	if visible or GameState.current != GameState.Phase.PLAYING:
		return
	_session += 1
	visible = true
	_on_progress(0.0)
	_status.text = "REPAIRING %s" % _region_name()
	_set_led(led_working, true)
	_typing.start(_lines_for(terminal.region_id if terminal else &""))
	_music.mute()
	opened.emit()


## Shell mode (12.1, C4): the player types commands until `commit` or `exit`. The game
## pauses meanwhile, so typing never moves the player.
func open_shell(scenario: TerminalScenario) -> void:
	if visible or GameState.current != GameState.Phase.PLAYING or scenario == null:
		return
	_session += 1
	_shell_mode = true
	visible = true
	process_mode = Node.PROCESS_MODE_ALWAYS
	_show_screen(_shell)
	_status.text = "TERMINAL %s" % _region_name()
	_set_led(led_working, true)
	_shell.start(scenario)
	get_tree().paused = true
	UiSfx.play(&"open")
	_music.mute()
	opened.emit()


func is_shell_open() -> bool:
	return visible and _shell_mode


## Circuit mode on its own (12.1, 12.2): fill the gate slots until every puzzle passes its
## test; `committed` goes out after the last one. The game pauses as in shell mode.
func open_circuit(puzzles: Array[CircuitPuzzle]) -> void:
	if visible or GameState.current != GameState.Phase.PLAYING or puzzles.is_empty():
		return
	_session += 1
	_circuit_mode = true
	_circuit_from_shell = false
	visible = true
	process_mode = Node.PROCESS_MODE_ALWAYS
	_show_screen(_circuit)
	_status.text = "CIRCUIT %s" % _region_name()
	_set_led(led_working, true)
	_circuit.start(puzzles)
	get_tree().paused = true
	UiSfx.play(&"open")
	_music.mute()
	opened.emit()


func is_circuit_open() -> bool:
	return visible and _circuit_mode


func close() -> void:
	if not visible:
		return
	_session += 1
	visible = false
	if _shell_mode or _circuit_mode:
		UiSfx.play(&"close")
		_shell_mode = false
		_circuit_mode = false
		_shell.stop()
		_circuit.stop()
		_show_screen(null)
		process_mode = Node.PROCESS_MODE_INHERIT
		get_tree().paused = false
	_set_led(led_working, false)
	_typing.stop()
	_keyboard.release_all()
	_click.stop_all()
	_music.unmute()
	closed.emit()


func _on_progress(ratio: float) -> void:
	if not visible or hold == null:
		return
	_bar.value = ratio
	_fill_style.bg_color = fill_start.lerp(fill_end, ratio)
	_time.text = "%.1f / %.1f s" % [ratio * hold.hold_time, hold.hold_time]


func _on_completed() -> void:
	if not visible:
		return
	_on_progress(1.0)
	_status.text = "REPAIR COMPLETE"
	_set_led(led_done, false)
	_typing.finish("> REPAIR COMPLETE")
	var session := _session
	await get_tree().create_timer(complete_time).timeout
	if session == _session:
		close()


func _on_committed() -> void:
	_status.text = "REPAIR VERIFIED"
	_set_led(led_done, false)
	committed.emit()
	var session := _session
	await get_tree().create_timer(complete_time, true).timeout
	if session == _session:
		close()


## The shell `circuit`: the circuit panel takes the screen until it passes or Esc.
func _on_circuit_requested(puzzles: Array[CircuitPuzzle]) -> void:
	if not _shell_mode:
		return
	_shell.stop()
	_circuit_mode = true
	_circuit_from_shell = true
	_show_screen(_circuit)
	_status.text = "CIRCUIT %s" % _region_name()
	_circuit.start(puzzles)


func _on_circuit_exited() -> void:
	if _circuit_from_shell:
		_back_to_shell("circuit: closed, not tested")
	else:
		close()


func _on_circuit_solved() -> void:
	if _circuit_from_shell:
		_shell.shell.sys.circuit_solved = true
		_back_to_shell("circuit: test passed, every row matches")
		return
	_status.text = "CIRCUIT VERIFIED"
	_set_led(led_done, false)
	committed.emit()
	var session := _session
	await get_tree().create_timer(complete_time, true).timeout
	if session == _session:
		close()


func _back_to_shell(note: String) -> void:
	_circuit.stop()
	_circuit_mode = false
	_show_screen(_shell)
	_status.text = "TERMINAL %s" % _region_name()
	_shell.resume(note)


## The shell or the circuit takes the screen's place (null: the self-typing screen); the
## hold's bar and timer have nothing to show then. The drawn keyboard belongs to the hold's
## self-typing look only: a shell or circuit shows the terminal screen alone (x, 19 Dec 2026),
## and the monitor takes the freed room.
func _show_screen(screen: Control) -> void:
	_keyboard.visible = screen == null
	_shell.visible = screen == _shell
	_circuit.visible = screen == _circuit
	_typing.visible = screen == null
	_bar.visible = screen == null
	_time.visible = screen == null


func _on_player_died() -> void:
	if hold:
		hold.cancel()
	close()


func _on_state_changed(_previous: GameState.Phase, current: GameState.Phase) -> void:
	if current != GameState.Phase.PLAYING:
		if hold:
			hold.cancel()
		close()


func _region_name() -> String:
	return String(terminal.region_id).to_upper() if terminal else "SYSTEM"


func _lines_for(region_id: StringName) -> PackedStringArray:
	for entry in region_lines:
		if entry.region_id == region_id:
			return entry.lines
	return region_lines[0].lines if not region_lines.is_empty() else PackedStringArray()


## The power light: a colour (glow included), blinking or steady.
func _set_led(color: Color, blink: bool) -> void:
	_led_style.bg_color = color
	_led_style.shadow_color = Color(color, 0.5)
	if _led_tween and _led_tween.is_valid():
		_led_tween.kill()
	_led.modulate.a = 1.0
	if blink:
		_led_tween = create_tween().set_loops()
		_led_tween.tween_property(_led, "modulate:a", 0.25, led_blink * 0.5)
		_led_tween.tween_property(_led, "modulate:a", 1.0, led_blink * 0.5)


## A copy of a control's StyleBoxFlat override, so recolouring it leaves the scene's one alone.
func _own_style(control: Control, style_name: StringName) -> StyleBoxFlat:
	var style := control.get_theme_stylebox(style_name).duplicate() as StyleBoxFlat
	control.add_theme_stylebox_override(style_name, style)
	return style
