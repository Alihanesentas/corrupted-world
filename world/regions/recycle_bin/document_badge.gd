## A compact room-only carry indicator and a short key receipt.
extends Control

const FONT := preload("res://assets/fonts/JetBrainsMono-Regular.ttf")
const Art := preload("res://world/regions/recycle_bin/recycle_art.gd")

var _text: String
var _accent: Color
var _key: bool = false


func show_document(title: String, kind: int) -> void:
	_text = title
	_accent = [Art.PAPER, Art.GOLD, Art.BLUE][kind]
	_display()


func show_key(xp: int) -> void:
	_key = true
	_text = "Recycle Bin Key   +%d XP" % xp
	_accent = Art.GOLD
	_display()
	var fade := create_tween()
	fade.tween_interval(2.4)
	fade.tween_property(self, ^"modulate:a", 0.0, 0.35)
	fade.tween_callback(hide)


func _display() -> void:
	var width := FONT.get_string_size(_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 62
	offset_left = -width * 0.5
	offset_right = width * 0.5
	show()
	queue_redraw()


func _draw() -> void:
	var background := StyleBoxFlat.new()
	background.bg_color = Color("09151af2")
	background.set_corner_radius_all(6)
	background.border_color = _accent.darkened(0.35)
	background.set_border_width_all(1)
	draw_style_box(background, Rect2(Vector2.ZERO, size))
	if _key:
		draw_circle(Vector2(16, 20), 5, _accent, false, 3.0)
		draw_line(Vector2(20, 20), Vector2(34, 20), _accent, 3.0)
		draw_line(Vector2(31, 20), Vector2(31, 26), _accent, 3.0)
	else:
		draw_colored_polygon(PackedVector2Array([Vector2(13, 9), Vector2(24, 9),
			Vector2(30, 15), Vector2(30, 31), Vector2(13, 31)]), _accent)
		for y in [18, 22, 26]:
			draw_line(Vector2(16, y), Vector2(26, y), Art.INK, 1.5)
	draw_string(FONT, Vector2(43, 26), _text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)
