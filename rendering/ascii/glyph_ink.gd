class_name GlyphInk
extends RefCounted
## Measures how much of one atlas cell a glyph covers (mean brightness, 0..1).


static func cell_ink(img: Image, origin: Vector2i, cell: int) -> float:
	var total := 0.0
	for y in cell:
		for x in cell:
			total += img.get_pixel(origin.x + x, origin.y + y).r
	return total / float(cell * cell)
