class_name CableView
extends Control
## A network cable and its port, drawn in code (7.1, the dead link router's panel). The port
## sits on the right; the cable comes in from the left and its plug slides toward the port as
## `ratio` goes from 0 to 1. At 1 the plug's front is seated in the port's opening. `connected`
## lights the port's LED. No textures: lines and boxes only, so it scales with the panel.

## How far in the plug is: 0 = pulled back, 1 = seated.
@export_range(0.0, 1.0, 0.01) var ratio: float = 0.0:
	set(value):
		ratio = clampf(value, 0.0, 1.0)
		queue_redraw()
## The port's LED is on (the link is up).
@export var connected: bool = false:
	set(value):
		connected = value
		queue_redraw()
## Share of the width the plug travels from 0 to 1.
@export_range(0.1, 0.8, 0.01) var travel: float = 0.42

@export_group("Colours")
@export var cable_color: Color = Color(0.25, 0.5, 0.85)
@export var plug_color: Color = Color(0.78, 0.86, 0.9, 0.85)
@export var contact_color: Color = Color(1.0, 0.82, 0.25)
@export var port_color: Color = Color(0.16, 0.17, 0.165)
@export var port_edge: Color = Color(0.32, 0.34, 0.33)
@export var opening_color: Color = Color(0.02, 0.025, 0.022)
@export var led_off: Color = Color(0.2, 0.22, 0.2)
@export var led_on: Color = Color(0.4, 1.0, 0.45)


func _draw() -> void:
	var w := size.x
	var h := size.y
	var mid := h * 0.5
	# Port: a box on the right with a dark opening on its left face.
	var port := Rect2(w * 0.7, mid - h * 0.32, w * 0.24, h * 0.64)
	draw_rect(port, port_color)
	draw_rect(port, port_edge, false, 2.0)
	var plug_size := Vector2(w * 0.16, h * 0.26)
	var depth := plug_size.x * 0.75
	var opening := Rect2(port.position.x, mid - plug_size.y * 0.5 - 3.0, depth, plug_size.y + 6.0)
	draw_rect(opening, opening_color)
	# Gold strips inside the opening: the port's pins.
	for i in 4:
		var y := opening.position.y + 6.0 + i * (opening.size.y - 12.0) / 3.0
		draw_line(Vector2(opening.end.x - 10.0, y), Vector2(opening.end.x - 2.0, y), contact_color, 1.5)
	var led := Rect2(port.end.x - 26.0, port.position.y + 10.0, 14.0, 8.0)
	draw_rect(led, led_on if connected else led_off)
	_label(Vector2(port.position.x + depth + 8.0, port.end.y - 12.0), "ETH0")

	# Plug: front at the opening's back wall when seated, `travel` of the width back at 0.
	var seated_front := opening.end.x - 2.0
	var front := seated_front - (1.0 - ratio) * travel * w
	var plug := Rect2(front - plug_size.x, mid - plug_size.y * 0.5, plug_size.x, plug_size.y)
	draw_rect(plug, plug_color)
	draw_rect(plug, port_edge, false, 1.5)
	# Its latch tab on top and its contacts on the front.
	var tab_from := Vector2(plug.position.x + plug.size.x * 0.25, plug.position.y)
	draw_line(tab_from, tab_from + Vector2(plug.size.x * 0.45, -plug_size.y * 0.25), plug_color.darkened(0.3), 3.0)
	for i in 4:
		var y := plug.position.y + 6.0 + i * (plug.size.y - 12.0) / 3.0
		draw_line(Vector2(plug.end.x - 8.0, y), Vector2(plug.end.x - 1.0, y), contact_color, 1.5)
	# Boot (strain relief) behind the plug, then the cable sagging in from the left edge.
	var boot := Rect2(plug.position.x - plug_size.x * 0.35, mid - plug_size.y * 0.3, plug_size.x * 0.35, plug_size.y * 0.6)
	draw_rect(boot, cable_color.darkened(0.25))
	var start := Vector2(0.0, mid + h * 0.28)
	var end := Vector2(boot.position.x, mid)
	var bend := Vector2(lerpf(start.x, end.x, 0.5), mid + h * 0.3)
	var points := PackedVector2Array()
	for i in 17:
		var t := i / 16.0
		points.append(start.lerp(bend, t).lerp(bend.lerp(end, t), t))
	draw_polyline(points, cable_color, maxf(4.0, h * 0.06), true)


func _label(at: Vector2, text: String) -> void:
	var font := get_theme_default_font()
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, port_edge.lightened(0.3))
