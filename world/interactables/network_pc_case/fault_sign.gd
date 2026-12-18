extends Node2D
## Project a small warning over the corresponding vent, above the ASCII pass.

@export var clearance: float = 2.45
var kind: int
var time: float = 0.0


func _ready() -> void:
	hide()


func track(source: Node3D, roof: float, current: bool) -> void:
	var camera := get_viewport().get_camera_3d()
	var at := source.to_global(Vector3(0, roof + clearance, -0.22))
	if camera == null or not source.is_visible_in_tree() or camera.is_position_behind(at):
		hide()
		return
	position = camera.unproject_position(at)
	visible = get_viewport_rect().has_point(position)
	if not visible:
		return
	time += get_process_delta_time()
	position.y += sin(time * 3.5) * 3.0
	var spacing := position.distance_to(camera.unproject_position(at + Vector3.RIGHT))
	scale = Vector2.ONE * minf(spacing / 52.0, 1.12 if current else 0.94)


func _draw() -> void:
	var ink: Color = [Color("fff247"), Color("ff3947"), Color("ff992d")][kind]
	draw_circle(Vector2.ZERO, 21, Color(ink, 0.22))
	draw_circle(Vector2.ZERO, 17, Color("10131b"))
	draw_arc(Vector2.ZERO, 17, 0, TAU, 40, ink, 1.5, true)
	match kind:
		0:
			draw_colored_polygon(PackedVector2Array([Vector2(1, -13), Vector2(-9, 2),
				Vector2(-1, 2), Vector2(-4, 13), Vector2(10, -3), Vector2(2, -3), Vector2(6, -13)]), ink)
		1:
			draw_line(Vector2(-8, -8), Vector2(8, 8), ink, 5, true)
			draw_line(Vector2(-8, 8), Vector2(8, -8), ink, 5, true)
		2:
			draw_colored_polygon(PackedVector2Array([Vector2(0, -13), Vector2(12, 9), Vector2(-12, 9)]), ink)
			draw_line(Vector2(0, -5), Vector2(0, 2), Color.BLACK, 3)
			draw_circle(Vector2(0, 5.5), 1.6, Color.BLACK)
