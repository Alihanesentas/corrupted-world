## Maps Storage's loose parts to the existing ShelfRows batches, without changing the prop.
extends RefCounted

# ShelfRows writes one contiguous run of each part per rack, in prop_transforms order.
class Part:
	var batch: MultiMesh
	var stride: int
	var offset: int
	var original: Transform3D

	func draw(rack: int, motion: Transform3D) -> void:
		batch.set_instance_transform(rack * stride + offset, motion * original)


class Item:
	var body: Part
	var detail: Part
	var half_size: Vector3
	var is_tray: bool

	func draw(rack: int, motion: Transform3D) -> void:
		body.draw(rack, motion)
		detail.draw(rack, motion)


var places: Array[Transform3D] = []
var items: Array[Item] = []
var empty: Dictionary[int, bool] = {}


func bind(shelves: ShelfRows) -> bool:
	places = shelves.prop_transforms()
	var prop := shelves.prop.instantiate()
	var ok := _collect(shelves, prop, ^"Boxes", [^"LightsLit", ^"LightsDim"], false)
	ok = ok and _collect(shelves, prop, ^"DiskSleds", [^"DiskLinesLit", ^"DiskLinesDim"], true)
	prop.free()
	if not ok:
		push_error("Storage rack contents do not match ShelfRows batches.")
		items.clear()
	return ok


func _collect(shelves: ShelfRows, prop: Node, path: NodePath, faces: Array[NodePath],
		tray: bool) -> bool:
	var source := prop.get_node(path) as RepeatMesh
	var bodies := _parts(shelves, source)
	var details: Array[Part] = []
	for face in faces:
		details.append_array(_parts(shelves, prop.get_node(face) as RepeatMesh))
	if bodies.is_empty() or bodies.size() != details.size():
		return false
	# Lit and dim faces are stored separately. Pair each with the nearest body on its side.
	for body in bodies:
		var item := Item.new()
		item.body = body
		item.is_tray = tray
		item.half_size = source.mesh.get_aabb().size * body.original.basis.get_scale() * 0.5
		var nearest := INF
		for detail in details:
			var distance := body.original.origin.distance_squared_to(detail.original.origin)
			if distance < nearest:
				item.detail = detail
				nearest = distance
		details.erase(item.detail)
		items.append(item)
	return true


func _parts(shelves: ShelfRows, source: RepeatMesh) -> Array[Part]:
	var parts: Array[Part] = []
	var material: Material = shelves.material_swaps.get(source.material, source.material)
	for child in shelves.get_children(true):
		var draw := child as MultiMeshInstance3D
		if not draw or draw.material_override != material or draw.multimesh.mesh != source.mesh:
			continue
		var count := source.transforms.size()
		if draw.multimesh.instance_count != count * places.size():
			break
		for i in count:
			var part := Part.new()
			part.batch = draw.multimesh
			part.stride = count
			part.offset = i
			part.original = source.transform * source.transforms[i]
			parts.append(part)
		break
	return parts


func hide(rack: int) -> void:
	empty[rack] = true
	# Keep hidden instances inside the room bounds, below the opaque floor.
	var below := places[rack].translated(Vector3.DOWN * 3.0)
	for item in items:
		item.draw(rack, below)


func restore() -> void:
	# Rebuild both bodies and faces from the prop layout, independently of the wave queue.
	for rack in places.size():
		for item in items:
			item.draw(rack, places[rack])
	empty.clear()
