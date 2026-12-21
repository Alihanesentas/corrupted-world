## High contrast edges and camera-projected legends for the ASCII view only.
extends Node3D

const Art := preload("res://world/regions/quarantine/quarantine_art.gd")
const Dress := preload("res://world/regions/quarantine/quarantine_dress.gd")

@onready var _post := get_node_or_null(^"../../../../AsciiPost") as MeshInstance3D
@onready var _dress: Dress = $"../Safety"
@onready var _overlay: CanvasLayer = $Legends
@onready var _ramp: CSGBox3D = $"../Geometry/Ramps/ExitRamp"
@onready var _ledge: CSGBox3D = $"../Geometry/Platforms/ExitLedge"
var _glass: Array[Node3D] = []
var _labels: Array[Label] = []


func _ready() -> void:
	var lines: Array[Transform3D] = []
	for block: CSGBox3D in [$"../Geometry/Walls/CoverA", $"../Geometry/Walls/CoverB", $"../Geometry/Walls/CoverC"]:
		_outline(lines, block, true)
	Art.batch(self, "CoverEdges", lines, Art.GOLD)
	lines.clear()
	_outline(lines, _ramp, false)
	_outline(lines, _ledge, false)
	for i in range(-2, 3):
		for side in [-1, 1]:
			var arrow := Basis(Vector3.UP, side * 0.52).scaled_local(Vector3(0.67, 0.045, 0.13))
			lines.append(_ramp.transform * Transform3D(arrow, Vector3(0.28 * side, 0.18, i * 1.13)))
	Art.batch(self, "RampEdges", lines, Art.MINT)
	for i in 4:
		var cell := get_node("../Enemies/Cell%d" % (i + 1))
		_glass.append(cell.get_node(^"Glass"))
		_glass.append(cell.get_node(^"Pane/Glass"))
	for sign in _dress.signs:
		var label := Label.new()
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.text = sign.text
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_override("font", Art.FONT)
		label.add_theme_font_size_override("font_size", 14 if sign.text.contains("\n") else 17)
		label.add_theme_constant_override("outline_size", 5)
		label.add_theme_color_override("font_outline_color", Art.INK)
		label.modulate = sign.modulate
		label.hide()
		_overlay.add_child(label)
		_labels.append(label)
	if _post:
		_post.visibility_changed.connect(_sync)
	_sync()


func _outline(lines: Array[Transform3D], block: CSGBox3D, corners: bool) -> void:
	var half := block.size * 0.5
	for side in [-1, 1]:
		var top := half.y + 0.035
		lines.append(block.transform * Transform3D(Basis.from_scale(Vector3(0.14, 0.06, block.size.z)),
			Vector3(side * (half.x - 0.07), top, 0)))
		lines.append(block.transform * Transform3D(Basis.from_scale(Vector3(block.size.x, 0.06, 0.14)),
			Vector3(0, top, side * (half.z - 0.07))))
		if corners:
			for end in [-1, 1]:
				lines.append(block.transform * Transform3D(Basis.from_scale(Vector3(0.12, block.size.y, 0.12)),
					Vector3(half.x * side, 0, half.z * end)))


func _sync() -> void:
	visible = _post != null and _post.is_visible_in_tree()
	_overlay.visible = visible
	for pane in _glass:
		pane.visible = not visible
	for sign in _dress.signs:
		sign.visible = not visible
	set_physics_process(visible)


func _physics_process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if not camera:
		return
	var local := to_local(camera.global_position)
	var near := absf(local.x) < 23 and absf(local.z) < 28
	_overlay.visible = near
	if not near:
		return
	for i in _labels.size():
		var label := _labels[i]
		var point := _dress.signs[i].global_position
		label.hide()
		if not camera.is_position_in_frustum(point):
			continue
		var ray := PhysicsRayQueryParameters3D.create(camera.global_position, point, 1)
		if not get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			continue
		label.reset_size()
		label.position = (camera.unproject_position(point) - label.size * 0.5).round()
		label.show()
