class_name CoreGateAscii
extends Node
## The Core gate's look in the ASCII view (F2), visual only: styles the gate wall
## and its stripe, and repeats the logic text and the three lamps as screen labels,
## because the ASCII pass turns 3D text into unreadable glyphs. Shown only while
## the ASCII pass is on; the gate's own labels and logic stay as they are.

@export var wall_style: AsciiStyle
@export var stripe_style: AsciiStyle
## Screen labels hide when the gate is farther than this from the camera (metres).
@export var max_distance: float = 32.0
## Screen text height per metre of a Label3D's font (Label3D: pixel_size 0.005).
@export var metres_per_font_pixel: float = 0.005
## Font size the screen labels are drawn at before scaling.
@export var base_font_size: int = 40

var _post: Node3D
# Each 3D label of the gate and its screen copy.
var _pairs: Dictionary[Label3D, Label] = {}

@onready var _gate: CoreGate = get_parent()
@onready var _layer: CanvasLayer = CanvasLayer.new()


func _ready() -> void:
	_tag(^"../Body/Mesh", wall_style)
	_tag(^"../Body/Stripe", stripe_style)
	_layer.layer = 5
	add_child(_layer)
	for path in [^"../Logic", ^"../Lamps/A", ^"../Lamps/B", ^"../Lamps/C"]:
		var source := get_node(path) as Label3D
		_pairs[source] = _screen_label(source)
	RegionState.region_flag_set.connect(_on_gate_changed.unbind(1))
	_bind_view.call_deferred()


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	var shown := _post != null and _post.is_visible_in_tree() and camera != null
	for source in _pairs:
		var label := _pairs[source]
		var at := source.global_position
		var visible_here := shown and source.is_visible_in_tree() and not camera.is_position_behind(at) \
			and camera.global_position.distance_to(at) <= max_distance
		label.visible = visible_here
		if not visible_here:
			continue
		var centre := camera.unproject_position(at)
		var per_metre := centre.distance_to(camera.unproject_position(at + camera.global_basis.x))
		var size := source.font_size * metres_per_font_pixel * per_metre / base_font_size
		label.scale = Vector2.ONE * size
		label.position = centre - label.size * 0.5


## The ASCII pass of the running game, if there is one (not in previews or tests).
func _bind_view() -> void:
	var scene := get_tree().current_scene
	if scene != null:
		_post = scene.get_node_or_null(^"AsciiPost") as Node3D
	_gate.wired.connect(_on_gate_changed)
	_copy_all()


func _tag(path: NodePath, style: AsciiStyle) -> void:
	var mesh := get_node_or_null(path)
	if mesh == null or style == null:
		return
	var tag := AsciiTag.new()
	tag.style = style
	mesh.add_child(tag)


func _screen_label(source: Label3D) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override(&"font_size", base_font_size)
	label.add_theme_constant_override(&"outline_size", 10)
	label.add_theme_color_override(&"font_outline_color", Color.BLACK)
	label.visible = false
	_layer.add_child(label)
	return label


## The gate rewrites its labels on these signals; copy them once it has.
func _on_gate_changed() -> void:
	_copy_all.call_deferred()


func _copy_all() -> void:
	for source in _pairs:
		var label := _pairs[source]
		label.text = source.text
		label.add_theme_color_override(&"font_color", source.modulate)
		label.reset_size()
		label.pivot_offset = label.size * 0.5
