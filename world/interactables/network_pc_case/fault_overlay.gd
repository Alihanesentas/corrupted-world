extends Node2D
## Animated vent effects in the case's 2D warning layer.

@export var max_scale: float = 1.25
@export var jet_count: int = 21
@export var cloud_count: int = 12
var kind: int
var elapsed: float
var lamp_on: bool
var softness := GradientTexture2D.new()


func _ready() -> void:
	hide()
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.54, 1.0])
	ramp.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.65), Color(1, 1, 1, 0)])
	softness.gradient = ramp
	softness.width = 64
	softness.height = 64
	softness.fill = GradientTexture2D.FILL_RADIAL
	softness.fill_from = Vector2(0.5, 0.5)
	softness.fill_to = Vector2(1, 0.5)


func track(source: Node3D, roof: float, seconds: float, lit: bool) -> void:
	var camera := get_viewport().get_camera_3d()
	var vent := source.to_global(Vector3(0, roof + 0.12, -0.22))
	if not camera or not camera.is_position_in_frustum(vent):
		hide()
		return
	position = camera.unproject_position(vent)
	var right := camera.global_basis.x
	var pixels := position.distance_to(camera.unproject_position(vent + right))
	scale = Vector2.ONE * minf(max_scale, pixels / 62.0)
	elapsed = seconds
	lamp_on = lit
	show()
	queue_redraw()


func _draw() -> void:
	match kind:
		0: _sparks()
		1: _lamp()
		2: _smoke()


func _halo(center: Vector2, radius: float, tint: Color) -> void:
	var half := Vector2.ONE * radius
	draw_texture_rect(softness, Rect2(center - half, half * 2), false, tint)


func _sparks() -> void:
	_halo(Vector2.ZERO, 22, Color(1, 0.56, 0.03, 0.7))
	for i in jet_count:
		var t := fposmod(elapsed * (1.55 + 0.17 * (i % 5)) + i * 0.618, 1.0)
		var drift := sin(i * 41.3) * 26.0
		var height := 42.0 + 32.0 * absf(cos(i * 17.7))
		var head := Vector2(drift * t, -height * t * (1.65 - 0.65 * t))
		var tail := head - Vector2(drift, -height * (1.65 - 1.3 * t)) * 0.105
		var alpha := 1.0 - smoothstep(0.7, 1.0, t)
		draw_line(tail, head, Color(1, 0.61, 0, alpha * 0.5), 4, true)
		draw_line(tail, head, Color(1, 0.93, 0.33, alpha), 1.8, true)
		draw_circle(head, 1.45, Color(1, 1, 0.94, alpha))
	draw_circle(Vector2.ZERO, 4, Color("fff9ba"))


func _lamp() -> void:
	var center := Vector2(0, -9)
	_halo(center, 35, Color(1, 0.02, 0.04, 0.8 if lamp_on else 0.14))
	draw_circle(center, 16, Color("60252e"))
	draw_arc(center, 15, 0, TAU, 48, Color("ffb599") if lamp_on else Color("b55152"), 2, true)
	draw_circle(center, 13, Color("ff1326") if lamp_on else Color("842635"))
	if lamp_on:
		_halo(center, 13, Color("ff6144"))
		draw_circle(center + Vector2(-4, -5), 4, Color("fff4d8"))


func _smoke() -> void:
	for i in cloud_count:
		var t := fposmod(elapsed * 0.63 + float(i) / cloud_count, 1.0)
		var x := sin(i * 2.4 + t * 4) * (3 + t * 10) + 6 * sin(t * 6 + elapsed)
		var center := Vector2(x, -4 - t * 72)
		var radius := 9.0 + 15.0 * t
		var alpha := smoothstep(0, 0.12, t) * (1.0 - smoothstep(0.52, 1, t))
		_halo(center, radius, Color(0.75, 0.8, 0.85, 0.65 * alpha))
		_halo(center + Vector2(-3, -2), radius * 0.74, Color(1, 1, 1, 0.58 * alpha))
