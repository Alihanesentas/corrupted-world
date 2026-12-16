class_name SequenceHint
extends Node3D
## The hint on the dead link room's wall (7.1): one lit plate per symbol of a RouterSequence's
## order, left to right, so the order is read from the wall. Plates of routers linked so far
## glow lit_color, the rest dark_color; a wrong press turns them all back.

@export var sequence: RouterSequence
## One symbol per plate, left to right: a TextMesh (a mesh, so the ASCII filter keeps it).
## Extra plates stay hidden.
@export var plates: Array[MeshInstance3D] = []
@export var dark_color: Color = Color(0.92, 0.95, 0.92)
@export var lit_color: Color = Color(1.0, 0.72, 0.3)
@export_range(0.0, 16.0, 0.1) var glow_energy: float = 4.0

var _glows: Array[StandardMaterial3D] = []


func _ready() -> void:
	for i in plates.size():
		var used := i < sequence.order.size()
		plates[i].visible = used
		var text := plates[i].mesh.duplicate() as TextMesh
		text.text = String(sequence.order[i]) if used else ""
		plates[i].mesh = text
		_glows.append(LinkRouter._glow_copy(plates[i]))
	sequence.progress_changed.connect(_on_progress_changed)
	_on_progress_changed(sequence.step, sequence.order.size())


func _on_progress_changed(step: int, _total: int) -> void:
	for i in plates.size():
		LinkRouter._tint(_glows[i], lit_color if i < step else dark_color, glow_energy)
