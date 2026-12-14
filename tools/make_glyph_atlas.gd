extends SceneTree
## Builds the ASCII glyph atlas (stage 2.1): one row per glyph set, drawn with
## JetBrains Mono, each row sorted dark -> bright by measured ink. Saves the PNG
## and a .txt report next to it. Opens a window briefly. Run from the repo root:
##   "$GODOT" --path . --script tools/make_glyph_atlas.gd -- <res://out.png> [cell_px]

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
# Frames to wait so the viewport has really drawn the labels.
const WAIT_FRAMES := 6

var frames := 0
var out_path := ""
var cell := 32
var viewport: SubViewport


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	out_path = args[0]
	cell = int(args[1]) if args.size() > 1 else 32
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
	var font: Font = load(FONT_PATH)
	# Largest size whose line (ascent + descent) still fits in the cell.
	var font_size := int(cell * 100.0 / font.get_height(100))
	var row := 0
	for glyphs: String in SETS.values():
		for i in glyphs.length():
			viewport.add_child(_glyph_label(glyphs[i], Vector2(i, row) * cell, font, font_size))
		row += 1


func _glyph_label(glyph: String, pos: Vector2, font: Font, font_size: int) -> Label:
	var label := Label.new()
	label.text = glyph
	label.position = pos
	label.size = Vector2(cell, cell)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_constant_override("line_spacing", 0)
	label.add_theme_color_override("font_color", Color.WHITE)
	return label


func _process(_delta: float) -> bool:
	frames += 1
	if frames < WAIT_FRAMES:
		return false
	var drawn := viewport.get_texture().get_image()
	drawn.convert(Image.FORMAT_L8)
	var atlas := Image.create(drawn.get_width(), drawn.get_height(), false, Image.FORMAT_L8)
	var report := "# row name: glyphs dark -> bright | ink %% per glyph (cell %d px)\n" % cell
	var row := 0
	for set_name: String in SETS:
		var glyphs: String = SETS[set_name]
		var sorted_glyphs := ""
		var inks := PackedStringArray()
		var order := _sorted_by_ink(drawn, glyphs, row)
		for i in order.size():
			var src := Vector2i(int(order[i].x), row) * cell
			atlas.blit_rect(drawn, Rect2i(src, Vector2i(cell, cell)), Vector2i(i, row) * cell)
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
		inks.append(Vector2(i, _ink(img, Vector2i(i, row) * cell)))
	inks.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.y < b.y)
	return inks


## Mean brightness of one cell: how much of it the glyph covers.
func _ink(img: Image, origin: Vector2i) -> float:
	var total := 0.0
	for y in cell:
		for x in cell:
			total += img.get_pixel(origin.x + x, origin.y + y).r
	return total / float(cell * cell)
