class_name PauseMenu
extends CanvasLayer
## Pause menu (8.1, 8.3). Shown while GameState is PAUSED (pause = Esc, handled by
## GameState); keeps working while the tree is paused. Resume, controls (8.4),
## volume, restart, main menu and quit.

@onready var _buttons: Control = %Buttons
@onready var _controls: Control = %ControlsPanel
@onready var _resume: Button = %Resume
@onready var _back: Button = %Back


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	GameState.state_changed.connect(_on_state_changed)
	_resume.pressed.connect(GameState.toggle_pause)
	%Controls.pressed.connect(_show_controls.bind(true))
	_back.pressed.connect(_show_controls.bind(false))
	%Restart.pressed.connect(GameState.restart_game)
	%Menu.pressed.connect(GameState.go_to_menu)
	%Quit.pressed.connect(GameState.quit_game)


## Runs before GameState's own pause handling: Esc on the controls panel only
## goes back to the buttons.
func _unhandled_input(event: InputEvent) -> void:
	if visible and _controls.visible and event.is_action_pressed("pause"):
		_show_controls(false)
		get_viewport().set_input_as_handled()


func _on_state_changed(_previous: GameState.Phase, current: GameState.Phase) -> void:
	visible = current == GameState.Phase.PAUSED
	if visible:
		_show_controls(false)


func _show_controls(on: bool) -> void:
	_controls.visible = on
	_buttons.visible = not on
	(_back if on else _resume).grab_focus.call_deferred()
