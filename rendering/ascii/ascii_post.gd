extends MeshInstance3D
## Full-screen ASCII pass. Gives the shader the ink of each glyph in its set,
## and the toggle_ascii action (F2) shows or hides it in any scene.

# Same size as glyph_ink in ascii_post.gdshader.
const MAX_GLYPHS := 16

@onready var _material: ShaderMaterial = get_surface_override_material(0)


func _ready() -> void:
	_material.set_shader_parameter("glyph_ink", _row_inks())
	# `-- --ascii` on the command line starts with ASCII on (screenshots, demo).
	if OS.get_cmdline_user_args().has("--ascii"):
		visible = true


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_ascii"):
		visible = not visible


## Ink of every glyph in the row the shader draws, measured from the atlas itself.
func _row_inks() -> PackedFloat32Array:
	var atlas: Texture2D = _material.get_shader_parameter("glyph_atlas")
	var img := atlas.get_image()
	if img.is_compressed():
		img.decompress()
	var columns: int = _material.get_shader_parameter("atlas_columns")
	var rows: int = _material.get_shader_parameter("atlas_rows")
	var row: int = _material.get_shader_parameter("glyph_row")
	var count: int = mini(_material.get_shader_parameter("glyph_count"), MAX_GLYPHS)
	var cell := Vector2i(img.get_width() / columns, img.get_height() / rows)
	var inks := PackedFloat32Array()
	inks.resize(MAX_GLYPHS)
	for i in count:
		inks[i] = GlyphInk.cell_ink(img, Vector2i(i, row) * cell, cell)
	return inks
