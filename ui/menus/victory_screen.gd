class_name VictoryScreen
extends CanvasLayer
## Victory screen (8.1, 8.3): appears when GameState enters VICTORY (boss
## defeated, decided 10 Dec 2026), stops the game and offers menu or quit.
## Shows the run's play time and deaths (decided 18 Dec 2026, x) and the "learned" block
## (12.17): one line per chapter solved this run, from LearnedLog; hidden when there is none.

@export var fade_seconds: float = 1.2

@onready var _root: Control = $Root
@onready var _menu: Button = %Menu
@onready var _stats: Label = %Stats
@onready var _learned: Control = %Learned
@onready var _learned_lines: Label = %Lines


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
	_stats.text = stats_text(GameState.play_seconds, GameState.deaths)
	set_learned(LearnedLog.lines())
	get_tree().paused = true
	_root.modulate.a = 0.0
	create_tween().set_ignore_time_scale().tween_property(_root, ^"modulate:a", 1.0, fade_seconds)
	_menu.grab_focus.call_deferred()


static func stats_text(seconds: float, deaths: int) -> String:
	return "uptime    %s\ncrashes   %d" % [GameState.format_duration(seconds), deaths]


## One line per thing the player learned (12.17); an empty list hides the block.
func set_learned(lines: PackedStringArray) -> void:
	_learned_lines.text = "\n".join(lines)
	_learned.visible = not lines.is_empty()
