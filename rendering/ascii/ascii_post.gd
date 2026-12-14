extends MeshInstance3D
## Full-screen ASCII pass. Gives the shader the ink of every glyph in the atlas
## and the AsciiTag mask, and the toggle_ascii action (F2) shows or hides it.

@onready var _material: ShaderMaterial = get_surface_override_material(0)
@onready var _mask: SubViewport = $AsciiMask


func _ready() -> void:
	_load_ink_table()
	_material.set_shader_parameter("ascii_mask", _mask.get_texture())
	visibility_changed.connect(_on_visibility_changed)
	_on_visibility_changed()
	# `-- --ascii` on the command line starts with ASCII on (screenshots, demo).
	if OS.get_cmdline_user_args().has("--ascii"):
		visible = true


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_ascii"):
		visible = not visible


## The mask view only draws while ASCII is on.
func _on_visibility_changed() -> void:
	_mask.render_target_update_mode = SubViewport.UPDATE_ALWAYS if is_visible_in_tree() else SubViewport.UPDATE_DISABLED


## Measures the atlas once and hands the shader each glyph's ink and the
## glyph count of every row, so the atlas tool's output is the only source.
func _load_ink_table() -> void:
	var atlas: Texture2D = _material.get_shader_parameter("glyph_atlas")
	var img := atlas.get_image()
	if img.is_compressed():
		img.decompress()
	var columns: int = _material.get_shader_parameter("atlas_columns")
	var rows: int = _material.get_shader_parameter("atlas_rows")
	var table := GlyphInk.ink_table(img, columns, rows)
	_material.set_shader_parameter("ink_table", ImageTexture.create_from_image(table))
	_material.set_shader_parameter("glyph_counts", GlyphInk.row_counts(table))
