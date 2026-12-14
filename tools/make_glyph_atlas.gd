extends SceneTree
## Builds the ASCII glyph atlas (stage 2.1): one row per glyph set, drawn with
## JetBrains Mono, each row sorted dark -> bright by measured ink. Saves the PNG
## and a .txt report next to it. Cells are as wide as one monospace glyph and
## LINE_HEIGHT em tall, so a glyph fills its cell like in a terminal.
## Opens a window briefly. Run from the repo root:
##   "$GODOT" --path . --script tools/make_glyph_atlas.gd -- <res://out.png> [cell_height_px]

const FONT_PATH := "res://assets/fonts/JetBrainsMono-Regular.ttf"
# Row order = the shader's glyph_row. Order inside a set does not matter: it is measured.
# Every set starts with a space so the darkest cells stay empty.
const SETS := {
	"default": " .:-=+*#%@",
	"floor": " .,:;i!",
	"enemy": " .;!?&$#",
	"player": " .-/\\|#@",
	"hub": " .:-",
	"memory": " 01i!",
	"network": " <>=-",
	"storage": " []#=",
	"core": " %&$#",
}
# Cell height in em. Tighter than the font's own line (~1.32 em) so glyphs fill
# the cell; long descenders such as `$` and `|` lose a pixel or two.
const LINE_HEIGHT := 1.2
# Frames to wait so the viewport has really drawn the labels.
const WAIT_FRAMES := 6

var frames := 0
var out_path := ""
var cell := Vector2i(16, 32)
var viewport: SubViewport


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	out_path = args[0]
	var cell_height := int(args[1]) if args.size() > 1 else 32
	var font: Font = load(FONT_PATH)
	var font_size := int(cell_height / LINE_HEIGHT)
	# Monospace: every glyph has the same advance, so one width fits all.
	cell = Vector2i(ceili(font.get_char_size("M".unicode_at(0), font_size).x), cell_height)
	var columns := 0
	for glyphs: String in SETS.values():
		columns = maxi(columns, glyphs.length())
	viewport = SubViewport.new()
	viewport.size = Vector2i(columns, SETS.size()) * cell
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(viewport)
	var bg := ColorRect.new()
	bg.color = Color.BLACK
	bg.size = Vector2(viewport.size)
	viewport.add_child(bg)
	var row := 0
	for glyphs: String in SETS.values():
		for i in glyphs.length():
			viewport.add_child(_glyph_cell(glyphs[i], Vector2i(i, row) * cell, font, font_size))
		row += 1


## One atlas cell: a clipping box with the glyph's line centred in it, so the
## line's overflow never draws into the neighbouring cells.
func _glyph_cell(glyph: String, pos: Vector2i, font: Font, font_size: int) -> Control:
	var box := Control.new()
	box.position = pos
	box.size = cell
	box.clip_contents = true
	var line_height := font.get_height(font_size)
	var label := Label.new()
	label.text = glyph
	label.position = Vector2(0.0, (cell.y - line_height) * 0.5)
	label.size = Vector2(cell.x, line_height)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_constant_override("line_spacing", 0)
	label.add_theme_color_override("font_color", Color.WHITE)
	box.add_child(label)
	return box


func _process(_delta: float) -> bool:
	frames += 1
	if frames < WAIT_FRAMES:
		return false
	var drawn := viewport.get_texture().get_image()
	drawn.convert(Image.FORMAT_L8)
	var atlas := Image.create(drawn.get_width(), drawn.get_height(), false, Image.FORMAT_L8)
	var report := "# row name: glyphs dark -> bright | ink %% per glyph (cell %d x %d px)\n" % [cell.x, cell.y]
	var row := 0
	for set_name: String in SETS:
		var glyphs: String = SETS[set_name]
		var sorted_glyphs := ""
		var inks := PackedStringArray()
		var order := _sorted_by_ink(drawn, glyphs, row)
		for i in order.size():
			var src := Vector2i(int(order[i].x), row) * cell
			atlas.blit_rect(drawn, Rect2i(src, cell), Vector2i(i, row) * cell)
			sorted_glyphs += glyphs[int(order[i].x)]
			inks.append("%.1f" % (order[i].y * 100.0))
		report += "%d %s: \"%s\" | %s\n" % [row, set_name, sorted_glyphs, " ".join(inks)]
		row += 1
	atlas.save_png(out_path)
	var report_path := out_path.get_basename() + ".txt"
	FileAccess.open(report_path, FileAccess.WRITE).store_string(report)
	print(report, "saved ", out_path, " and ", report_path)
	return true


## Columns of one row sorted by ink, darkest first. x = column, y = ink (0..1).
func _sorted_by_ink(img: Image, glyphs: String, row: int) -> Array[Vector2]:
	var inks: Array[Vector2] = []
	for i in glyphs.length():
		inks.append(Vector2(i, GlyphInk.cell_ink(img, Vector2i(i, row) * cell, cell)))
	inks.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.y < b.y)
	return inks

