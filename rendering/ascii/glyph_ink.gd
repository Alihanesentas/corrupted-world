class_name GlyphInk
extends RefCounted
## Measures glyph ink in the atlas and builds the ink table the ASCII shader reads.

# Most glyphs one atlas row (one glyph set) may hold.
const MAX_GLYPHS := 64


## How much of one atlas cell a glyph covers (mean brightness, 0..1).
static func cell_ink(img: Image, origin: Vector2i, cell: Vector2i) -> float:
	var total := 0.0
	for y in cell.y:
		for x in cell.x:
			total += img.get_pixel(origin.x + x, origin.y + y).r
	return total / float(cell.x * cell.y)


## Ink of every glyph, one atlas row per image row (x = glyph, y = row).
## Rows are sorted dark -> bright, so the shader can binary-search them.
static func ink_table(atlas: Image, columns: int, rows: int) -> Image:
	var cell := Vector2i(atlas.get_width() / columns, atlas.get_height() / rows)
	var table := Image.create(MAX_GLYPHS, rows, false, Image.FORMAT_RF)
	for row in rows:
		for i in mini(columns, MAX_GLYPHS):
			var ink := cell_ink(atlas, Vector2i(i, row) * cell, cell)
			table.set_pixel(i, row, Color(ink, 0.0, 0.0))
	return table


## Glyphs in each row: the space at column 0 has no ink, every later glyph has
## some, and unused cells at the end of a row are empty again.
static func row_counts(table: Image) -> PackedInt32Array:
	var counts := PackedInt32Array()
	for row in table.get_height():
		var count := 1
		for i in range(1, table.get_width()):
			if table.get_pixel(i, row).r > 0.0:
				count = i + 1
		counts.append(count)
	return counts
