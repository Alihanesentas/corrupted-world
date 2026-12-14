class_name WeaponPreview
extends Node3D
## The inventory's turning weapon: its own little 3D world inside a SubViewport,
## drawn by its own ASCII pass (zoom off, fixed rows), so a weapon looks the
## same here as in the hand.

## Turns per second (radians).
@export var turn_speed: float = 0.8
## Longest side of the model after fitting, in metres (the camera frames ~2 m).
@export var fit_size: float = 1.7
## Glyph rows in the preview.
@export var rows: float = 46.0
## The model leans this far from upright, so its edges read as / and \ glyphs.
@export var tilt_degrees: float = 50.0

@onready var _pivot: Node3D = $Pivot
@onready var _ascii: MeshInstance3D = $AsciiPost
var _model: Node3D


func _ready() -> void:
	var material: ShaderMaterial = _ascii.get_surface_override_material(0)
	material.set_shader_parameter("follow_zoom", false)
	material.set_shader_parameter("rows", rows)


func _process(delta: float) -> void:
	_pivot.rotate_y(turn_speed * delta)


## Shows a weapon model (null = nothing, the ASCII picture is enough).
func show_model(scene: PackedScene) -> void:
	if _model != null:
		_model.queue_free()
		_model = null
	_pivot.rotation = Vector3.ZERO
	if scene == null:
		return
	_model = scene.instantiate() as Node3D
	_pivot.add_child(_model)
	_model.rotation_degrees.z = tilt_degrees
	_fit(_model)


## Centres the model on the pivot and scales its longest side to fit_size.
## The box is measured in pivot space, so the tilt is already in it.
func _fit(model: Node3D) -> void:
	var box := AABB()
	var first := true
	for node in model.find_children("*", "VisualInstance3D", true, false):
		var visual := node as VisualInstance3D
		var local := _pivot.global_transform.affine_inverse() * visual.global_transform * visual.get_aabb()
		box = local if first else box.merge(local)
		first = false
	if first:
		return
	var scale_by := fit_size / maxf(box.get_longest_axis_size(), 0.01)
	model.scale = Vector3.ONE * scale_by
	model.position = -box.get_center() * scale_by
