class_name GameOverScreen
extends CanvasLayer
## Game over screen: appears when GameState enters GAME_OVER (the last life is gone). The tree
## is paused meanwhile. Offers the last checkpoint, a new run or the main menu.
## GameState counts lives only while a node of the group game_over_screen is in the scene.

@export var fade_seconds: float = 0.8

@onready var _root: Control = $Root
@onready var _continue: Button = %Continue


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group(&"game_over_screen")
	visible = false
	GameState.state_changed.connect(_on_state_changed)
	_continue.pressed.connect(GameState.continue_from_checkpoint)
	%Restart.pressed.connect(GameState.restart_game)
	%Menu.pressed.connect(GameState.go_to_menu)


func _on_state_changed(_previous: GameState.Phase, current: GameState.Phase) -> void:
	visible = current == GameState.Phase.GAME_OVER
	if not visible:
		return
	_root.modulate.a = 0.0
	create_tween().set_ignore_time_scale().tween_property(_root, ^"modulate:a", 1.0, fade_seconds)
	_continue.grab_focus.call_deferred()
