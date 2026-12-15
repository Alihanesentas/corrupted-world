class_name AsciiTwins
extends Node
## Gives every mesh in the scene a twin on render layer 20, drawn in the flat
## colour of its style number (AsciiTag above it, else its material's style in
## `materials`, else 0 = "no style"). Only the mask camera sees layer 20, so the
## ASCII shader knows which style every cell shows, and reads that style's
## values from the style table this node keeps. Unstyled meshes are twinned too
## (0), so they hide styled ones behind them like in the game view.

const MASK_LAYER := 20
const MASK_SHADER := preload("res://rendering/ascii/ascii_mask.gdshader")
const TWIN_META := &"ascii_twin"
# Style numbers 1..255; the mask stores number / 256 (exact in a half float).
const MAX_STYLES := 256
# Style table pixels per style (see _write_style).
const TABLE_WIDTH := 3

@export var materials: AsciiMaterialMap
## Off in previews (inventory): the wall hole follows the game's player, not this view.
@export var use_cutout: bool = true

# Number and shared mask material of every style in use.
var _style_ids: Dictionary[AsciiStyle, int] = {}
var _mask_materials: Dictionary[int, ShaderMaterial] = {}
var _table := Image.create(TABLE_WIDTH, MAX_STYLES, false, Image.FORMAT_RGBAF)
var _table_texture: ImageTexture

@onready var _post_material: ShaderMaterial = (get_parent() as MeshInstance3D).get_surface_override_material(0)


func _ready() -> void:
	_table_texture = ImageTexture.create_from_image(_table)
	_post_material.set_shader_parameter("style_table", _table_texture)
	get_tree().node_added.connect(_on_node_added)
	# Wait a frame: scripts such as bit_grid.gd build meshes in _ready and CSG
	# shapes build theirs deferred.
	await get_tree().process_frame
	# Only this view's meshes: a preview SubViewport has its own ASCII pass.
	_twin_tree(get_viewport())


func _on_node_added(node: Node) -> void:
	if node is GeometryInstance3D and not node.has_meta(TWIN_META) and node.get_viewport() == get_viewport():
		# Deferred: whoever added it may set its mesh right after.
		_add_twin.call_deferred(node)


func _twin_tree(node: Node) -> void:
	# Internal children too: props like bit_grid.gd keep their meshes there.
	for child in node.get_children(true):
		# A nested view (inventory preview) is twinned by its own ASCII pass.
		if child is SubViewport:
			continue
		_twin_tree(child)
	if node is GeometryInstance3D:
		_add_twin(node)


func _add_twin(node: GeometryInstance3D) -> void:
	if not is_instance_valid(node) or not node.is_inside_tree() or node.has_meta(TWIN_META):
		return
	# Not the ASCII quad itself.
	if node == get_parent():
		return
	var twin := _twin_of(node)
	if twin == null:
		return
	node.set_meta(TWIN_META, true)
	twin.set_meta(TWIN_META, true)
	twin.layers = 1 << (MASK_LAYER - 1)
	twin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	twin.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	# Moving procedural meshes (the cable) are never culled by a stale box.
	twin.extra_cull_margin = node.extra_cull_margin
	# As a child with no offset it follows every move of the original.
	node.add_child(twin, false, Node.INTERNAL_MODE_BACK)
	if node is MeshInstance3D and not node.skeleton.is_empty():
		twin.skeleton = twin.get_path_to(node.get_node(node.skeleton))


## A bare copy with mask materials, or null for nodes without a mesh.
func _twin_of(node: GeometryInstance3D) -> GeometryInstance3D:
	var mesh: Mesh = null
	var twin: GeometryInstance3D = null
	if node is MeshInstance3D and node.mesh != null:
		mesh = node.mesh
		twin = MeshInstance3D.new()
		twin.mesh = mesh
		twin.skin = node.skin
	elif node is MultiMeshInstance3D and node.multimesh != null and node.multimesh.mesh != null:
		mesh = node.multimesh.mesh
		twin = MultiMeshInstance3D.new()
		twin.multimesh = node.multimesh
	elif node is CSGShape3D and node.is_root_shape():
		# Only the root shape draws; its mesh is the result of all CSG children.
		var csg: Array = node.get_meshes()
		if csg.size() < 2:
			return null
		mesh = csg[1]
		twin = MeshInstance3D.new()
		twin.mesh = mesh
		twin.transform = csg[0]
	else:
		return null
	_paint(twin, node, mesh)
	return twin


## One mask material for the whole twin, or one per surface when the surfaces
## have different styles (a CSG region mixing floor and wall materials).
func _paint(twin: GeometryInstance3D, node: GeometryInstance3D, mesh: Mesh) -> void:
	var tag := _tag_above(node)
	if tag != null and tag.hand_style != null and node is MeshInstance3D and node.skin != null:
		twin.material_override = _hand_material(tag, node.skin)
		return
	if tag != null or mesh.get_surface_count() <= 1 or not twin is MeshInstance3D:
		var style := tag.style if tag != null else _material_style(node, mesh, 0)
		twin.material_override = _mask_material(style)
		return
	for i in mesh.get_surface_count():
		twin.set_surface_override_material(i, _mask_material(_material_style(node, mesh, i)))


func _material_style(node: GeometryInstance3D, mesh: Mesh, surface: int) -> AsciiStyle:
	if materials == null:
		return null
	var material := node.material_override
	if material == null and node is MeshInstance3D:
		material = node.get_surface_override_material(surface)
	if material == null and surface < mesh.get_surface_count():
		material = mesh.surface_get_material(surface)
	return materials.styles.get(material)


func _tag_above(node: Node) -> AsciiTag:
	while node != null:
		for child in node.get_children():
			if child is AsciiTag and child.style != null:
				return child
		node = node.get_parent()
	return null


func _mask_material(style: AsciiStyle) -> ShaderMaterial:
	var id := _style_id(style)
	if not _mask_materials.has(id):
		var material := ShaderMaterial.new()
		material.shader = MASK_SHADER
		material.set_shader_parameter("code", Vector3(id / float(MAX_STYLES), 0.0, 0.0))
		material.set_shader_parameter("use_cutout", use_cutout)
		_mask_materials[id] = material
	return _mask_materials[id]


## Mask material of a skinned mesh whose hand bones draw with the tag's hand style.
func _hand_material(tag: AsciiTag, skin: Skin) -> ShaderMaterial:
	var material := _mask_material(tag.style).duplicate() as ShaderMaterial
	material.set_shader_parameter("use_hand", true)
	material.set_shader_parameter("hand_code", Vector3(_style_id(tag.hand_style) / float(MAX_STYLES), 0.0, 0.0))
	material.set_shader_parameter("hand_bones", tag.hand_bone_bits(skin))
	return material


## Number of a style (0 for none). A new style gets the next free row.
func _style_id(style: AsciiStyle) -> int:
	if style == null:
		return 0
	if not _style_ids.has(style):
		var id := mini(_style_ids.size() + 1, MAX_STYLES - 1)
		_style_ids[style] = id
		_write_style(id, style)
	return _style_ids[style]


## Row `id` of the style table:
## (0) glyph set, brightness, depth fade, flags; (1) colour rgb, colour mix; (2) bold.
func _write_style(id: int, style: AsciiStyle) -> void:
	_table.set_pixel(0, id, Color(style.glyph_set, style.brightness, style.depth_fade, style.flags()))
	var c := style.colour
	_table.set_pixel(1, id, Color(c.r, c.g, c.b, style.colour_mix))
	_table.set_pixel(2, id, Color(style.bold, 0.0, 0.0, 0.0))
	_table_texture.update(_table)
