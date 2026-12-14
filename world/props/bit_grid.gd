@tool
class_name BitGrid
extends Node3D
## Floor carpet of memory cells: one flat plate per cell, most dim ("0"), some lit ("1"),
## a few corrupt (rust). Lit cells come in short runs along x so rows read like bytes.
## Three MultiMeshes built at load time (not saved, same reason as repeat_mesh.gd). No collision.

## Area covered, in metres (x, z), centred on this node.
@export var size := Vector2(10, 10):
	set(value):
		size = value
		_rebuild()
## Cell pitch in metres.
@export var cell := 1.0:
	set(value):
		cell = value
		_rebuild()
## Dark gap between plates; it draws the grid lines.
@export var gap := 0.1:
	set(value):
		gap = value
		_rebuild()
## Share of cells that are lit.
@export_range(0.0, 1.0) var on_ratio := 0.12:
	set(value):
		on_ratio = value
		_rebuild()
## Share of lit runs that are corrupt instead (only inside corrupt_area if it has a size).
@export_range(0.0, 1.0) var corrupt_ratio := 0.0:
	set(value):
		corrupt_ratio = value
		_rebuild()
## Local x/z rectangle where corrupt runs may appear. Empty = anywhere.
@export var corrupt_area := Rect2():
	set(value):
		corrupt_area = value
		_rebuild()
## Local x/z rectangles with no plates (under slabs, platforms, ramps).
@export var exclude: Array[Rect2] = []:
	set(value):
		exclude = value
		_rebuild()
@export var random_seed := 1:
	set(value):
		random_seed = value
		_rebuild()
@export var off_material: Material:
	set(value):
		off_material = value
		_rebuild()
@export var on_material: Material:
	set(value):
		on_material = value
		_rebuild()
@export var corrupt_material: Material:
	set(value):
		corrupt_material = value
		_rebuild()

const PLATE_HEIGHT := 0.01
## Longest run of lit cells.
const MAX_RUN := 4

var _layers: Array[MultiMeshInstance3D] = []


func _ready() -> void:
	# Internal children: not saved into the scene file.
	for i in 3:
		var inst := MultiMeshInstance3D.new()
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(inst, false, Node.INTERNAL_MODE_FRONT)
		_layers.append(inst)
	_rebuild()


func _rebuild() -> void:
	if _layers.is_empty():
		return
	# Cell centres per layer: off, on, corrupt.
	var cells: Array[Array] = [[], [], []]
	var rng := RandomNumberGenerator.new()
	rng.seed = random_seed
	var cols := int(size.x / cell)
	var rows := int(size.y / cell)
	var origin := Vector2(-cols * cell / 2.0 + cell / 2.0, -rows * cell / 2.0 + cell / 2.0)
	# Average run length is (1 + MAX_RUN) / 2, so start runs at this rate to hit on_ratio.
	var run_start := on_ratio / ((1.0 + MAX_RUN) / 2.0)
	for r in rows:
		var run_left := 0
		var run_kind := 1
		for c in cols:
			var p := origin + Vector2(c * cell, r * cell)
			if _excluded(p):
				run_left = 0
				continue
			if run_left == 0 and rng.randf() < run_start:
				run_left = rng.randi_range(1, MAX_RUN)
				run_kind = 1
				var in_area := corrupt_area.size == Vector2.ZERO or corrupt_area.has_point(p)
				if in_area and rng.randf() < corrupt_ratio:
					run_kind = 2
			var kind := 0
			if run_left > 0:
				kind = run_kind
				run_left -= 1
			cells[kind].append(Vector3(p.x, PLATE_HEIGHT / 2.0, p.y))
	var plate := BoxMesh.new()
	plate.size = Vector3(cell - gap, PLATE_HEIGHT, cell - gap)
	var materials: Array[Material] = [off_material, on_material, corrupt_material]
	for i in 3:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = plate
		mm.instance_count = cells[i].size()
		for j in cells[i].size():
			mm.set_instance_transform(j, Transform3D(Basis.IDENTITY, cells[i][j]))
		_layers[i].multimesh = mm
		_layers[i].material_override = materials[i]


func _excluded(p: Vector2) -> bool:
	for rect in exclude:
		if rect.has_point(p):
			return true
	return false
