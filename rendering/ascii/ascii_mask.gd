extends SubViewport
## Mask view for the ASCII pass: a copy of the game camera that sees only the
## AsciiTag twins (render layer 20), so each cell knows which asset it shows.

## Mask size as a share of the screen. Cells are several pixels wide, so half is plenty.
@export_range(0.1, 1.0, 0.05) var resolution_scale: float = 0.5

@onready var _camera: Camera3D = $MaskCamera
@onready var _screen: Viewport = get_parent().get_viewport()
var _source: Camera3D


func _ready() -> void:
	_camera.cull_mask = 1 << (AsciiTwins.MASK_LAYER - 1)
	_screen.size_changed.connect(_fit_screen)
	_fit_screen()


func _enter_tree() -> void:
	# Right before drawing, after every script has moved the game camera this frame.
	RenderingServer.frame_pre_draw.connect(_follow_camera)


func _exit_tree() -> void:
	RenderingServer.frame_pre_draw.disconnect(_follow_camera)


func _fit_screen() -> void:
	size = Vector2i((Vector2(_screen.get_visible_rect().size) * resolution_scale).max(Vector2.ONE))


func _follow_camera() -> void:
	if not is_node_ready():
		return
	var game_camera := _screen.get_camera_3d()
	if game_camera == null:
		return
	if game_camera != _source:
		_source = game_camera
		# The game view never needs the twins; skip drawing them there.
		_source.set_cull_mask_value(AsciiTwins.MASK_LAYER, false)
	_camera.global_transform = _source.global_transform
	_camera.projection = _source.projection
	_camera.fov = _source.fov
	_camera.size = _source.size
	_camera.near = _source.near
	_camera.far = _source.far
	_camera.keep_aspect = _source.keep_aspect
	_camera.h_offset = _source.h_offset
	_camera.v_offset = _source.v_offset
