extends Control
## Vector instruments in a 1000 by 560 monitor coordinate system.

const MONO := preload("res://assets/fonts/JetBrainsMono-Regular.ttf")
const GREEN := Color("73ff95")
const WHITE := Color("ddf6e6")
const DIM := Color("27413b")
const STEEL := Color("728681")
const DARK := Color("0c1413")
var accent: Color
var elapsed: float
var fill: float
var spin: float


func box(x: float, y: float, w: float, h: float, color: Color) -> void:
	draw_rect(Rect2(x, y, w, h), color)


func line(x: float, y: float, end_x: float, end_y: float, color: Color, width: float) -> void:
	draw_line(Vector2(x, y), Vector2(end_x, end_y), color, width, true)


func write(x: float, y: float, text: String, pixels: int, ink: Color) -> void:
	draw_string(MONO, Vector2(x, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, ink)


func meter(title: String, reading: String, level: float, ink: Color) -> void:
	box(735, 102, 214, 275, DARK)
	line(735, 102, 735, 377, DIM, 2)
	write(756, 140, title, 17, WHITE)
	write(756, 194, reading, 32, ink)
	for i in 12:
		box(759, 348 - i * 11, 163, 7, ink if i < roundi(level * 12) else DIM)


func power_view() -> void:
	var y := 109.0 + 110 * smoothstep(0.0, 0.97, fill)
	for i in 5:
		var x := 296 + 32 * i
		line(x, 80, x, y + 16, accent if i % 2 == 0 else STEEL, 14)
	box(204, 307, 320, 71, STEEL)
	box(217, 316, 294, 54, DARK)
	for i in 12:
		box(232 + 23 * i, 322, 12, 34, Color("503f23"))
		box(232 + 23 * i, y + 84, 12, 40, accent)
	box(213, y, 302, 92, WHITE)
	box(224, y + 8, 280, 73, STEEL)
	box(245, y + 19, 236, 51, DARK)
	write(277, y + 53, "ATX  /  24 PIN", 20, accent)
	if fill > 0.71 and elapsed < 3.24:
		for i in 22:
			var phase := fmod(elapsed * 5 + i * 0.37, 1.0)
			var start := Vector2(218 if i % 2 else 510, 313)
			var ray := Vector2.from_angle(i * 2.4 + floorf(elapsed * 13)) * 85
			draw_line(start + ray * phase, start + ray * (phase + 0.24), WHITE if i % 3 else accent, 3)
	meter("VOLTAGE", "%.1f V" % (12 * fill), fill, accent)


func data_view() -> void:
	for col in 21:
		var shift := elapsed * (64 + 12 * (col % 6)) + col * 49
		for row in 12:
			var y := fmod(shift + row * 24, 288.0)
			var bit := (row * 7 + col * 3 + int(shift / 24) + col * row) % 2
			write(57 + col * 31, 105 + y, str(bit), 17, Color(accent, 0.18 + 0.5 * y / 288))
	var x := 115.0 + 237 * smoothstep(0.0, 0.96, fill)
	box(491, 158, 162, 171, STEEL)
	box(500, 169, 140, 149, DARK)
	for i in 7:
		box(505, 189 + i * 16, 78, 6, accent)
	box(47, 211, x - 40, 67, Color("b32e3b"))
	for i in 5:
		line(47, 217 + i * 12, x, 217 + i * 12, Color("f35655"), 4)
	box(x + 131, 192, 50, 105, WHITE)
	box(x, 182, 145, 124, Color("354a4b"))
	box(x + 9, 191, 126, 106, DARK)
	write(x + 24, 252, "SATA III", 20, WHITE)
	meter("DATA LINK", "SYNC %d%%" % int(fill * 100), fill, accent)


func gpu_view() -> void:
	box(80, 207, 591, 176, Color("485658"))
	box(90, 217, 570, 156, Color("182522"))
	box(68, 191, 13, 208, WHITE)
	box(131, 383, 400, 13, Color("e4b456"))
	for i in 2:
		var center := Vector2(231 + 287 * i, 296)
		draw_circle(center, 75, DARK)
		draw_arc(center, 71, 0, TAU, 64, accent, 3, true)
		for blade in 9:
			var angle := spin + blade * TAU / 9
			var polygon := PackedVector2Array()
			for p: Vector2 in [Vector2(14, -4), Vector2(54, -29), Vector2(63, -6), Vector2(18, 10)]:
				polygon.append(center + p.rotated(angle))
			draw_colored_polygon(polygon, STEEL)
		draw_circle(center, 17, accent)
		draw_circle(center, 9, DARK)
	var y := 93.0 + 61 * smoothstep(0, 0.94, fill)
	for i in 4:
		line(327 + 31 * i, 80, 327 + 31 * i, y, accent if i % 2 else STEEL, 12)
	box(303, y, 143, 67, WHITE)
	for i in 8:
		var x := 312 + (i % 4) * 32
		var py := y + 6 + floori(i / 4.0) * 29
		box(x, py, 26, 24, DARK)
		box(x + 8, py + 7, 10, 10, accent)
	meter("TEMPERATURE", "%d °C" % roundi(96 - 54 * fill), 1 - 0.65 * fill,
		Color("ff6849").lerp(GREEN, fill))
