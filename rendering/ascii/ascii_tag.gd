class_name AsciiTag
extends Node
## Put under a model: the ASCII pass draws every mesh of the parent with its own
## glyph set, brightness and depth fade. Each mesh gets a twin on render layer 20
## in a flat code colour; only the mask camera (ascii_mask.gd) sees that layer.

const MASK_LAYER := 20
const MASK_SHADER := preload("res://rendering/ascii/ascii_mask.gdshader")
# Code step per glyph set, so a set survives blending and rounding (16 sets max).
const SET_STEP := 1.0 / 16.0

## Atlas row to draw with (same order as SETS in tools/make_glyph_atlas.gd).
@export_enum("default", "floor", "enemy", "player", "hub", "memory", "network", "storage", "core")
var glyph_set: int = 0
## Multiplies the brightness of this asset before its glyph is picked.
@export_range(0.0, 2.0, 0.05) var brightness: float = 1.0
## How much this asset dims with distance (0 = never fades).
@export_range(0.0, 1.0, 0.05) var depth_fade: float = 0.6

var _material := ShaderMaterial.new()


func _ready() -> void:
	_material.shader = MASK_SHADER
	_material.set_shader_parameter("code", code())
	# Wait a frame: the parent may still be adding children, scripts such as
	# bit_grid.gd build their meshes in _ready, and CSG shapes build theirs deferred.
	await get_tree().process_frame
	_add_twins(get_parent())


## r = set (+1, so 0 means "no tag"), g = brightness / 2, b = depth fade.
func code() -> Vector3:
	return Vector3((glyph_set + 1) * SET_STEP, brightness * 0.5, depth_fade)


func _add_twins(node: Node) -> void:
	# Internal children too: props like bit_grid.gd keep their meshes there.
	for child in node.get_children(true):
		# A subtree with its own tag is drawn by that tag (the closest one wins).
		if not child.get_children().any(func(c: Node) -> bool: return c is AsciiTag):
			_add_twins(child)
	var twin := _twin_of(node)
	if twin == null:
		return
	twin.layers = 1 << (MASK_LAYER - 1)
	twin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	twin.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	twin.material_override = _material
	# As a child with no offset it follows every move of the original.
	node.add_child(twin, false, Node.INTERNAL_MODE_BACK)
	if node is MeshInstance3D and not node.skeleton.is_empty():
		twin.skeleton = twin.get_path_to(node.get_node(node.skeleton))


## A bare copy of a mesh, multimesh or root CSG node, or null for any other node.
func _twin_of(node: Node) -> GeometryInstance3D:
	if node is MeshInstance3D and node.mesh != null:
		var mesh_twin := MeshInstance3D.new()
		mesh_twin.mesh = node.mesh
		mesh_twin.skin = node.skin
		return mesh_twin
	if node is MultiMeshInstance3D and node.multimesh != null:
		var multi_twin := MultiMeshInstance3D.new()
		multi_twin.multimesh = node.multimesh
		return multi_twin
	if node is CSGShape3D and node.is_root_shape():
		# Only the root shape draws; its mesh is the result of all CSG children.
		var csg: Array = node.get_meshes()
		if csg.size() < 2:
			return null
		var csg_twin := MeshInstance3D.new()
		csg_twin.mesh = csg[1]
		csg_twin.transform = csg[0]
		return csg_twin
	return null
