extends Control
## Main menu (8.1, 8.3): start, controls (8.4), volume and quit, in the terminal
## look. Keyboard and gamepad move between buttons through Godot's focus (ui_up /
## ui_down / ui_accept); the first button has focus when a panel opens.

@onready var _title: Label = %Title
@onready var _buttons: Control = %Buttons
@onready var _controls: Control = %ControlsPanel
@onready var _start: Button = %Start
@onready var _back: Button = %Back


func _ready() -> void:
	GameState.change_state(GameState.Phase.MENU)
	_title.text = "> " + String(ProjectSettings.get_setting("application/config/name", "")).to_upper() + "_"
	_start.pressed.connect(GameState.start_game)
	%Controls.pressed.connect(_show_controls.bind(true))
	_back.pressed.connect(_show_controls.bind(false))
	%Quit.pressed.connect(GameState.quit_game)
	_show_controls(false)
	_add_continue()
	_add_linux_setup()


## The real Linux line (Docker check and install) sits above the buttons.
func _add_linux_setup() -> void:
	var panel := LinuxSetupPanel.new()
	panel.name = "LinuxSetup"
	_buttons.get_parent().add_child(panel)
	_buttons.get_parent().move_child(panel, _buttons.get_index())


func _unhandled_input(event: InputEvent) -> void:
	if _controls.visible and event.is_action_pressed("pause"):
		_show_controls(false)
		get_viewport().set_input_as_handled()


func _show_controls(on: bool) -> void:
	_controls.visible = on
	_buttons.visible = not on
	(_back if on else _start).grab_focus.call_deferred()


## "continue": shown when a save was pushed; checks out HEAD and goes into the game.
func _add_continue() -> void:
	if not SaveRepo.has_saves():
		return
	var button := Button.new()
	button.name = "Continue"
	button.text = "> continue (HEAD %s)" % SaveRepo.head
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.pressed.connect(func() -> void:
		SaveRepo.checkout(SaveRepo.head)
		GameState.continue_game())
	_buttons.add_child(button)
	_buttons.move_child(button, 0)
	button.grab_focus.call_deferred()
