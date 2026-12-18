class_name MapText
extends RefCounted
## A page of coloured glyphs for the map screen (8.5, x 17 Dec 2026): one glyph and one colour
## per cell, markers and labels written on top, then turned into BBCode for a RichTextLabel.

var columns: int = 0
var rows: int = 0
var glyphs: Array[PackedStringArray] = []
var colours: Array[Array] = []


func _init(columns_wide: int = 0, rows_high: int = 0, colour: Color = Color.WHITE) -> void:
	columns = columns_wide
	rows = rows_high
	for row in rows:
		var line := PackedStringArray()
		line.resize(columns)
		line.fill(" ")
		var tint: Array[Color] = []
		tint.resize(columns)
		tint.fill(colour)
		glyphs.append(line)
		colours.append(tint)


func set_cell(cell: Vector2i, glyph: String, colour: Color) -> void:
	if cell.y >= 0 and cell.y < rows and cell.x >= 0 and cell.x < columns:
		glyphs[cell.y][cell.x] = glyph
		colours[cell.y][cell.x] = colour


## Writes text from a cell to the right (cut at the page's edge).
func stamp(text: String, at: Vector2i, colour: Color) -> void:
	for i in text.length():
		set_cell(at + Vector2i(i, 0), text[i], colour)


## Where a label starts so it sits centred on `centre` without covering a marker: it moves
## up a row (then down) when a marker would fall under it.
func label_cell(label: String, centre: Vector2i, markers: Array[Vector2i]) -> Vector2i:
	var start := centre - Vector2i(label.length() / 2, 0)
	for shift in [0, -1, 1, -2, 2]:
		var at := Vector2i(start.x, clampi(start.y + shift, 0, maxi(rows - 1, 0)))
		var covers := markers.any(func(m: Vector2i) -> bool:
			return m.y == at.y and m.x >= at.x and m.x < at.x + label.length())
		if not covers:
			return at
	return start


## The rows as BBCode, one colour tag per run of equal colours; brackets escaped.
func to_bbcode() -> String:
	var out := PackedStringArray()
	for row in rows:
		var line := ""
		var run := ""
		var run_colour: Color = colours[row][0] if columns > 0 else Color.WHITE
		for column in columns:
			var colour: Color = colours[row][column]
			if colour != run_colour:
				line += "[color=#%s]%s[/color]" % [run_colour.to_html(false), run]
				run = ""
				run_colour = colour
			var glyph := glyphs[row][column]
			run += "[lb]" if glyph == "[" else ("[rb]" if glyph == "]" else glyph)
		line += "[color=#%s]%s[/color]" % [run_colour.to_html(false), run]
		out.append(line)
	return "\n".join(out)


## The arrow for a flat facing direction: ^ north (-z), > east (+x), v south, < west.
static func arrow_for(facing: Vector3) -> String:
	if absf(facing.x) > absf(facing.z):
		return ">" if facing.x > 0.0 else "<"
	return "v" if facing.z > 0.0 else "^"
