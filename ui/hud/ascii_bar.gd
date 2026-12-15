class_name AsciiBar
extends Label
## A text bar in the terminal look: `INTEGRITY [#########.......]  56/100`.
## Set with set_value(); turns `low_colour` under `low_ratio` and flashes on
## demand. Used by the HUD for HP and XP (8.2).

@export var title: String = "HP"
## Cells between the brackets.
@export_range(4, 64) var cells: int = 20
@export var fill_char: String = "#"
@export var empty_char: String = "."
@export var colour: Color = Color(0.72, 0.92, 0.74)
@export var low_colour: Color = Color(1.0, 0.3, 0.35)
## Below this share the bar turns low_colour. 0 = never.
@export_range(0.0, 1.0) var low_ratio: float = 0.3

var current: int = 0
var maximum: int = 1


func _ready() -> void:
	_redraw()


func set_value(value: int, max_value: int) -> void:
	current = value
	maximum = maxi(max_value, 1)
	_redraw()


## Bright white for a moment, back to the bar colour (hit feedback).
func flash(seconds: float = 0.25) -> void:
	modulate = Color(2.0, 2.0, 2.0)
	create_tween().set_ignore_time_scale().tween_property(self, ^"modulate", Color.WHITE, seconds)


## The bar text for value/max_value in `cells` cells, rounded so any value above
## zero shows at least one cell and only a full value fills them all.
static func bar_text(value: int, max_value: int, cell_count: int, fill: String = "#", empty: String = ".") -> String:
	var ratio := clampf(float(value) / float(maxi(max_value, 1)), 0.0, 1.0)
	var filled := int(floor(ratio * cell_count))
	if value > 0 and filled == 0:
		filled = 1
	if value < max_value and filled == cell_count:
		filled = cell_count - 1
	return "[" + fill.repeat(filled) + empty.repeat(cell_count - filled) + "]"


func _redraw() -> void:
	var width := str(maximum).length()
	text = "%s %s %*d/%d" % [title, bar_text(current, maximum, cells, fill_char, empty_char), width, current, maximum]
	var low := low_ratio > 0.0 and float(current) / float(maximum) < low_ratio
	add_theme_color_override(&"font_color", low_colour if low else colour)
