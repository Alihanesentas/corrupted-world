@tool
extends Node3D
## Visual links inside Storage's solid shelf rows. Each gap width shares one cable mesh.

const CABLE := preload("res://world/props/cable.tscn")
const SHEATH := preload("res://world/props/materials/storage_rack_cable.tres")
const STRIPE := preload("res://world/props/materials/storage_rack_line.tres")

# Key: index of the second rack in each selected pair in ShelfRows.prop_transforms().
# Signed profile: positive on the south/west face, negative on the opposite face.
# Keep floor runs on the rack margins, away from hints, boxes and door approaches.
const FLOOR_RUNS := {
	1: 2, 2: -3, 3: 1, 4: 4,
	6: 3, 8: 4, 10: 2, 12: 1,
	14: 1, 15: -1, 17: 3,
	19: 3, 20: -1, 22: -4, 24: 2, 25: -3, 27: 1, 28: -4,
	30: -2, 32: 3, 34: -2, 35: -1, 37: 4, 39: 2,
	42: 1, 44: -3, 46: 4, 48: -2, 50: 1,
	53: 4, 55: -2, 56: 1, 58: -3,
	61: 2, 63: -4, 64: 1,
}


func _ready() -> void:
	var shelves := get_parent() as ShelfRows
	var batches := {}
	var floor_batches: Dictionary[int, RepeatMesh] = {}
	var racks := shelves.prop_transforms()
	for i in range(1, racks.size()):
		var a := racks[i - 1]
		var b := racks[i]
		var along := a.origin.direction_to(b.origin)
		var gap := a.origin.distance_to(b.origin) - shelves.prop_length
		# Skip row boundaries. Alternating racks face opposite ways.
		if gap <= 0.0 or gap > 1.0:
			continue
		if absf(along.dot(a.basis.x)) < 0.999 or absf(along.dot(b.basis.x)) < 0.999:
			continue
		var width := snappedf(gap, 0.01)
		if not batches.has(width):
			var batch := RepeatMesh.new()
			batch.mesh = _cable_mesh(width)
			batches[width] = batch
		var links: RepeatMesh = batches[width]
		var frame := Basis(along, Vector3.UP, along.cross(Vector3.UP))
		var joint := Transform3D(frame, (a.origin + b.origin) * 0.5)
		if width <= 0.4:
			links.transforms.append(joint.translated_local(Vector3(0.0, 1.965, 0.0)))
		else:
			links.transforms.append(joint.translated_local(Vector3(0.0, 1.93, -0.19)))
			var lower := joint.translated_local(Vector3(0.0, 1.55, 0.26))
			links.transforms.append(lower.scaled_local(Vector3(1.0, 1.25, 0.9)))
		if FLOOR_RUNS.has(i):
			var run: int = FLOOR_RUNS[i]
			var profile := absi(run)
			if not floor_batches.has(profile):
				var group := RepeatMesh.new()
				group.mesh = _floor_mesh(profile)
				floor_batches[profile] = group
			var face := joint if run > 0 else joint.rotated_local(Vector3.UP, PI)
			floor_batches[profile].transforms.append(face)
	for batch: RepeatMesh in batches.values():
		add_child(batch, false, Node.INTERNAL_MODE_FRONT)
	for group: RepeatMesh in floor_batches.values():
		add_child(group, false, Node.INTERNAL_MODE_FRONT)


func _cable_mesh(width: float) -> Mesh:
	var path := Curve3D.new()
	path.bake_interval = 0.012
	var half := width * 0.5 + 0.025
	# Offset the sockets in tight gaps so the cable stays visible from above.
	var offset := 0.23 if width <= 0.4 else 0.0
	var bend := Vector3(width * 0.26, -width * 0.43, width * 0.08)
	path.add_point(Vector3(-half, 0.0, -offset), Vector3.ZERO, bend)
	path.add_point(Vector3(half, 0.0, offset), Vector3(-bend.x, bend.y, bend.z))
	return _build_mesh(path, 0.05)


func _floor_mesh(profile: int) -> Mesh:
	# Left/right socket positions along the row and their rail heights.
	var sockets: Vector4
	match profile:
		1: sockets = Vector4(-0.68, 1.04, 0.88, 0.58)
		2: sockets = Vector4(-1.17, 1.5, 0.79, 0.08)
		3: sockets = Vector4(-0.82, 0.58, 1.32, 1.04)
		_: sockets = Vector4(-1.35, 0.58, 1.18, 1.5)
	var path := Curve3D.new()
	path.bake_interval = 0.015
	var left := sockets.x
	var right := sockets.z
	var floor_y := 0.052
	# Round both drops into the floor with horizontal tangents so the cable stays above it.
	path.add_point(Vector3(left, sockets.y, 0.39), Vector3.ZERO, Vector3(0, 0, 0.32))
	path.add_point(Vector3(left + 0.22, floor_y, 0.78),
			Vector3(-0.32, 0, -0.12), Vector3(0.29, 0, 0.11))
	var mid := (left + right) * 0.5
	var slack := 0.63 + 0.11 * profile
	var tangent := Vector3(0.15 * (right - left), 0, 0.0)
	path.add_point(Vector3(mid - 0.09, floor_y, slack), -tangent, tangent)
	path.add_point(Vector3(right - 0.28, floor_y, 0.73),
			Vector3(-0.24, 0, 0.04), Vector3(0.31, 0, -0.052))
	path.add_point(Vector3(right, sockets.w, 0.39), Vector3(0, 0, 0.34))
	return _build_mesh(path, 0.036)


func _build_mesh(path: Curve3D, radius: float) -> Mesh:
	var cable := CABLE.instantiate() as PropCableMesh
	cable.curve = path
	cable.radius = radius
	cable.line_width = radius * 0.94
	cable.body_material = SHEATH
	cable.line_material = STRIPE
	# cable.tscn builds its two surfaces on entering the tree. Keep only the shared mesh.
	add_child(cable, false, Node.INTERNAL_MODE_FRONT)
	var mesh := (cable.get_child(0, true) as MeshInstance3D).mesh
	cable.free()
	return mesh
