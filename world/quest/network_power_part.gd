extends QuestShard
## Walk-through power components with a projected marker above the F2 pass.

enum Kind { FUSE, REGULATOR, ADAPTER }
const TINT := [Color("ffb64a"), Color("48f2d2"), Color("92baff")]
const METAL := Color("d5ecff")
const DARK := Color("203146")
const BRASS := Color("ffc15d")
var kind: int
var _ascii: Node3D
var _marker: Label


func _ready() -> void:
	super()
	var tag := AsciiTag.new()
	tag.name = "AsciiTag"
	tag.style = AsciiStyle.new()
	tag.style.glyph_set = 14
	tag.style.brightness = 1.65
	tag.style.depth_fade = 0.0
	tag.style.outline = true
	tag.style.gap = true
	tag.style.colour = TINT[kind]
	tag.style.colour_mix = 0.72
	tag.style.bold = 0.7
	add_child(tag)
	match kind:
		Kind.FUSE: _fuse()
		Kind.REGULATOR: _regulator()
		Kind.ADAPTER: _adapter()
	_label.font_size = 84
	_label.outline_size = 14
	var scene := get_tree().current_scene
	if scene:
		_ascii = scene.get_node_or_null(^"AsciiPost") as Node3D
	if _ascii:
		var overlay := CanvasLayer.new()
		overlay.layer = 1
		add_child(overlay)
		_marker = Label.new()
		_marker.text = glyph
		_marker.add_theme_color_override(&"font_color", color)
		_marker.add_theme_color_override(&"font_outline_color", Color.BLACK)
		_marker.add_theme_constant_override(&"outline_size", 6)
		_marker.add_theme_font_size_override(&"font_size", 21)
		_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_marker.hide()
		overlay.add_child(_marker)


func _process(delta: float) -> void:
	super(delta)
	_label.position.y += 0.48
	if not is_instance_valid(_ascii):
		return
	_label.visible = not _ascii.is_visible_in_tree()
	var camera := get_viewport().get_camera_3d()
	var at := _label.global_position
	_marker.visible = not _label.visible and camera != null and camera.is_position_in_frustum(at)
	if _marker.visible:
		_marker.position = (camera.unproject_position(at) - _marker.size * 0.5).round()


func _fuse() -> void:
	_tube(0.23, 1.06, 0.28, 0.0, TINT[kind])
	_tube(0.245, 0.13, 0.28, 0.0, METAL)
	for sign_x in [-1, 1]:
		_tube(0.28, 0.25, 0.28, sign_x * 0.53, METAL)
		_tube(0.29, 0.07, 0.28, sign_x * 0.43, DARK)


func _regulator() -> void:
	_box(Vector3(1.18, 0.16, 0.95), Vector3(0, 0.10, 0), TINT[kind])
	_box(Vector3(0.9, 0.18, 0.69), Vector3(0, 0.25, -0.06), DARK)
	for i in 5:
		_box(Vector3(0.09, 0.25, 0.64), Vector3((i - 2) * 0.18, 0.46, -0.06), METAL)
	for i in 3:
		_box(Vector3(0.12, 0.09, 0.35), Vector3((i - 1) * 0.33, 0.12, 0.54), BRASS)


func _adapter() -> void:
	_box(Vector3(1.06, 0.53, 0.79), Vector3(0, 0.28, 0), DARK)
	_box(Vector3(1.09, 0.56, 0.22), Vector3(0, 0.28, -0.16), TINT[kind])
	_box(Vector3(0.45, 0.14, 0.22), Vector3(0, 0.61, 0.18), METAL)
	for i in 4:
		_box(Vector3(0.13, 0.20, 0.39), Vector3((i - 1.5) * 0.24, 0.24, 0.54), BRASS)


func _tube(radius_m: float, length_m: float, y: float, x: float, tint: Color) -> void:
	var tube := CylinderMesh.new()
	tube.top_radius = radius_m
	tube.bottom_radius = radius_m
	tube.height = length_m
	tube.radial_segments = 12
	_piece(tube, Vector3(x, y, 0), tint).rotation.z = PI / 2.0


func _box(dimensions: Vector3, at: Vector3, tint: Color) -> void:
	var box := BoxMesh.new()
	box.size = dimensions
	_piece(box, at, tint)


func _piece(mesh: PrimitiveMesh, at: Vector3, tint: Color) -> MeshInstance3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.metallic = 0.3
	mat.emission_enabled = true
	mat.emission = tint
	mat.emission_energy_multiplier = 1.8 if tint == TINT[kind] else 0.35
	mesh.material = mat
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.position = at
	add_child(piece)
	return piece
