@tool
class_name ShelfRows
extends Node3D
## Lines straight rows with copies of one prop scene, drawn as one MultiMesh per prop part. Visual only.

# A maze of 80 separate shelf scenes would cost about a thousand draw calls; one
# MultiMesh per part (side, board, box, light...) costs about a dozen. Collision is
# not made here: the region keeps plain boxes in the old wall footprints, so the
# baked NavMesh stays valid. Built at load time, not saved (see repeat_mesh.gd).

## Prop to copy. Its MeshInstance3D and RepeatMesh parts are read; its collision is ignored.
@export var prop: PackedScene:
	set(value):
		prop = value
		_rebuild()
## Length of one prop along its local x axis, in metres.
@export var prop_length := 2.0:
	set(value):
		prop_length = value
		_rebuild()
## Each row is a floor line from (x, y) to (z, w) in local metres, i.e. Vector4(x1, z1, x2, z2).
@export var rows: Array[Vector4] = []:
	set(value):
		rows = value
		_rebuild()
## Smallest gap between two props in a row; the rest of the row length is shared out evenly.
@export var min_gap := 0.12:
	set(value):
		min_gap = value
		_rebuild()
## Turn every other prop around, so the same prop does not repeat exactly along a row.
@export var alternate_flip := true:
	set(value):
		alternate_flip = value
		_rebuild()
## The prop's own material -> the material to draw it with here (region colours).
@export var material_swaps: Dictionary[Material, Material] = {}:
	set(value):
		material_swaps = value
		_rebuild()

var _instances: Array[MultiMeshInstance3D] = []


func _ready() -> void:
	_rebuild()


## Where each prop stands, one transform per prop.
func prop_transforms() -> Array[Transform3D]:
	var result: Array[Transform3D] = []
	for row in rows:
		var start := Vector3(row.x, 0.0, row.y)
		var end := Vector3(row.z, 0.0, row.w)
		var length := start.distance_to(end)
		if length < 0.01:
			continue
		var count := maxi(1, floori((length + min_gap) / (prop_length + min_gap)))
		var step := length / count
		var along := (end - start) / length
		var basis := Basis(along, Vector3.UP, along.cross(Vector3.UP))
		for i in count:
			var flip := alternate_flip and i % 2 == 1
			var b := basis.rotated(Vector3.UP, PI) if flip else basis
			result.append(Transform3D(b, start + along * step * (i + 0.5)))
	return result


func _rebuild() -> void:
	if not is_inside_tree():
		return
	for instance in _instances:
		instance.queue_free()
	_instances.clear()
	if prop == null:
		return
	var parts := _read_parts()
	var places := prop_transforms()
	for key: Array in parts:
		var locals: Array = parts[key]
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.mesh = key[0]
		multimesh.instance_count = places.size() * locals.size()
		var i := 0
		for place in places:
			for local: Transform3D in locals:
				multimesh.set_instance_transform(i, place * local)
				i += 1
		var instance := MultiMeshInstance3D.new()
		instance.multimesh = multimesh
		instance.material_override = key[1]
		# Internal child: not saved into the scene file.
		add_child(instance, false, Node.INTERNAL_MODE_FRONT)
		_instances.append(instance)


## Groups the prop's drawn parts by [mesh, material] -> transforms inside the prop.
func _read_parts() -> Dictionary:
	var parts := {}
	var root := prop.instantiate()
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		stack.append_array(node.get_children())
		if node is MeshInstance3D and node.mesh != null:
			var material: Material = node.material_override
			if material == null:
				material = node.get_surface_override_material(0)
			_add_part(parts, node.mesh, material, _local_to(root, node))
		elif node is RepeatMesh and node.mesh != null:
			var base := _local_to(root, node)
			for t: Transform3D in node.transforms:
				_add_part(parts, node.mesh, node.material, base * t)
	root.free()
	return parts


func _add_part(parts: Dictionary, mesh: Mesh, material: Material, local: Transform3D) -> void:
	var key := [mesh, material_swaps.get(material, material)]
	if not parts.has(key):
		parts[key] = []
	parts[key].append(local)


## Transform of node relative to root, read from the scene data (root is not in the tree).
func _local_to(root: Node, node: Node) -> Transform3D:
	var result := Transform3D.IDENTITY
	while node != root:
		if node is Node3D:
			result = node.transform * result
		node = node.get_parent()
	return result
