class_name PauseMenu
extends CanvasLayer
## Pause menu (8.1, 8.3). Shown while GameState is PAUSED (pause = Esc, handled by
## GameState); keeps working while the tree is paused. Resume, controls (8.4),
## volume, restart, main menu and quit.

@onready var _buttons: Control = %Buttons
@onready var _controls: Control = %ControlsPanel
@onready var _resume: Button = %Resume
@onready var _back: Button = %Back
var _saves: SavesPanel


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
	_add_saves()


## "saves (git log)" under Resume, and its screen beside the buttons.
func _add_saves() -> void:
	_saves = SavesPanel.new()
	_saves.visible = false
	_buttons.get_parent().add_child(_saves)
	_saves.closed.connect(_show_saves.bind(false))
	var button := Button.new()
	button.name = "Saves"
	button.text = "> saves (git log)"
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.pressed.connect(_show_saves.bind(true))
	_buttons.add_child(button)
	_buttons.move_child(button, _resume.get_index() + 1)


func _show_saves(on: bool) -> void:
	_saves.visible = on
	_buttons.visible = not on
	if on:
		_saves.refresh()
	else:
		_resume.grab_focus.call_deferred()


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
		if _saves:
			_saves.visible = false


func _show_controls(on: bool) -> void:
	_controls.visible = on
	_buttons.visible = not on
	(_back if on else _resume).grab_focus.call_deferred()
