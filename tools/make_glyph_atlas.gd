extends SceneTree
## Renders a horizontal strip of glyphs (dark to bright) to a PNG for the ASCII
## shader. Rough version for stage 1.12, uses Godot's default font; stage 2.1
## replaces it with JetBrains Mono. Opens a window briefly. Run from repo root:
##   "$GODOT" --path . --script tools/make_glyph_atlas.gd -- <out.png> [cell_px]

const GLYPHS := " .:-=+*#%@"
var frames := 0
var out_path := ""
var viewport: SubViewport


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	out_path = args[0]
	var cell := int(args[1]) if args.size() > 1 else 32
	viewport = SubViewport.new()
	viewport.size = Vector2i(cell * GLYPHS.length(), cell)
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(viewport)
	var bg := ColorRect.new()
	bg.color = Color.BLACK
	bg.size = Vector2(viewport.size)
	viewport.add_child(bg)
	for i in GLYPHS.length():
		var label := Label.new()
		label.text = GLYPHS[i]
		label.position = Vector2(i * cell, 0)
		label.size = Vector2(cell, cell)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", int(cell * 0.9))
		label.add_theme_color_override("font_color", Color.WHITE)
		viewport.add_child(label)


func _process(_delta: float) -> bool:
	frames += 1
	if frames == 6:
		viewport.get_texture().get_image().save_png(out_path)
		print("saved ", out_path)
		return true
	return false
