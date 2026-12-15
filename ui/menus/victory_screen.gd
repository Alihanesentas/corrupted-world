class_name VictoryScreen
extends CanvasLayer
## Victory screen (8.1, 8.3): appears when GameState enters VICTORY (boss
## defeated, decided 10 Dec 2026), stops the game and offers menu or quit.

@export var fade_seconds: float = 1.2

@onready var _root: Control = $Root
@onready var _menu: Button = %Menu


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	GameState.state_changed.connect(_on_state_changed)
	_menu.pressed.connect(GameState.go_to_menu)
	%Quit.pressed.connect(GameState.quit_game)


func _on_state_changed(_previous: GameState.Phase, current: GameState.Phase) -> void:
	if current != GameState.Phase.VICTORY:
		visible = false
		return
	visible = true
	get_tree().paused = true
	_root.modulate.a = 0.0
	create_tween().set_ignore_time_scale().tween_property(_root, ^"modulate:a", 1.0, fade_seconds)
	_menu.grab_focus.call_deferred()
