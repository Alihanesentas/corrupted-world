class_name LivesLabel
extends Label
## The HUD line under the HP bar with the lives left: "LIVES 2/3", red on the last one.
## Written only when Events.lives_changed arrives.

const NORMAL := Color(0.4, 1.0, 0.65, 1)
const LAST := Color(1.0, 0.3, 0.4, 1)


func _ready() -> void:
	add_theme_font_size_override(&"font_size", 14)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	Events.lives_changed.connect(_show_lives)
	_show_lives(GameState.lives, GameState.MAX_LIVES)


func _show_lives(current: int, max_lives: int) -> void:
	text = "LIVES %d/%d" % [current, max_lives]
	add_theme_color_override(&"font_color", NORMAL if current > 1 else LAST)
