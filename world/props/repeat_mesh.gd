@tool
class_name RepeatMesh
extends Node3D
## Draws one mesh at many transforms (contacts, chips, lights) with a MultiMesh built at load time.

# The MultiMesh is built here instead of saved in the scene: a saved MultiMesh
# raises "Instance count must be 0" errors when the editor reloads the scene.

@export var mesh: Mesh:
	set(value):
		mesh = value
		_rebuild()
@export var material: Material:
	set(value):
		material = value
		_rebuild()
@export var transforms: Array[Transform3D] = []:
	set(value):
		transforms = value
		_rebuild()

var _instance: MultiMeshInstance3D


func _ready() -> void:
	# Internal child: not saved into the scene file.
	_instance = MultiMeshInstance3D.new()
	add_child(_instance, false, Node.INTERNAL_MODE_FRONT)
	_rebuild()


func _rebuild() -> void:
	if _instance == null:
		return
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh
	multimesh.instance_count = transforms.size()
	for i in transforms.size():
		multimesh.set_instance_transform(i, transforms[i])
	_instance.multimesh = multimesh
	_instance.material_override = material
