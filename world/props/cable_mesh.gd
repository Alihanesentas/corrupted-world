@tool
class_name PropCableMesh
extends Node3D
## Draws a dark cable along a curve with a glowing data line kept on its upper side.

@export var curve: Curve3D:
	set(value):
		if curve != null and curve.changed.is_connected(_rebuild):
			curve.changed.disconnect(_rebuild)
		curve = value
		if curve != null:
			curve.changed.connect(_rebuild)
		_rebuild()
@export_range(0.005, 0.2, 0.001, "suffix:m") var radius: float = 0.022:
	set(value):
		radius = value
		_rebuild()
@export_range(0.002, 0.1, 0.001, "suffix:m") var line_width: float = 0.012:
	set(value):
		line_width = value
		_rebuild()
@export_range(4, 16) var sides: int = 8:
	set(value):
		sides = value
		_rebuild()
## Distance between cross-sections. Smaller = smoother bends, more triangles.
@export_range(0.01, 0.2, 0.005, "suffix:m") var step: float = 0.03:
	set(value):
		step = value
		_rebuild()
## Where the data line faces where the cable hangs straight down.
@export var hanging_side: Vector3 = Vector3(0, 0, -1):
	set(value):
		hanging_side = value
		_rebuild()
@export var body_material: Material:
	set(value):
		body_material = value
		_rebuild()
@export var line_material: Material:
	set(value):
		line_material = value
		_rebuild()

var _mesh_instance: MeshInstance3D


func _ready() -> void:
	# Internal child: not saved into the scene file.
	_mesh_instance = MeshInstance3D.new()
	add_child(_mesh_instance, false, Node.INTERNAL_MODE_FRONT)
	_rebuild()


func _rebuild() -> void:
	if _mesh_instance == null:
		return
	if curve == null or curve.point_count < 2:
		_mesh_instance.mesh = null
		return
	var points := _sample_points()
	var frames: Array[Basis] = []
	for i in points.size():
		frames.append(_frame(points, i))
	var mesh := ArrayMesh.new()
	_add_surface(mesh, _build_body(points, frames), body_material)
	_add_surface(mesh, _build_line(points, frames), line_material)
	_mesh_instance.mesh = mesh


func _sample_points() -> PackedVector3Array:
	var length := curve.get_baked_length()
	var count := maxi(2, ceili(length / step) + 1)
	var points := PackedVector3Array()
	for i in count:
		points.append(curve.sample_baked(length * i / (count - 1), true))
	return points


## Basis per cross-section: x = side, y = line direction ("up"), z = tangent.
func _frame(points: PackedVector3Array, i: int) -> Basis:
	var a := points[maxi(i - 1, 0)]
	var b := points[mini(i + 1, points.size() - 1)]
	var t := (b - a).normalized()
	var up := Vector3.UP - t * t.dot(Vector3.UP)
	var hang := hanging_side - t * t.dot(hanging_side)
	# Near vertical the world up vanishes, so blend towards hanging_side.
	var blend := clampf(1.0 - up.length() * 2.0, 0.0, 1.0)
	var u := up + hang * blend
	if u.length_squared() < 0.000001:
		u = t.cross(Vector3.RIGHT)
	u = u.normalized()
	var s := t.cross(u).normalized()
	u = s.cross(t)
	return Basis(s, u, t)


func _build_body(points: PackedVector3Array, frames: Array[Basis]) -> Array:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	for i in points.size():
		for k in sides:
			var angle := TAU * k / sides
			var dir := frames[i].y * cos(angle) + frames[i].x * sin(angle)
			verts.append(points[i] + dir * radius)
			normals.append(dir)
	for i in points.size() - 1:
		for k in sides:
			var v00 := i * sides + k
			var v01 := i * sides + (k + 1) % sides
			var v10 := v00 + sides
			var v11 := v01 + sides
			indices.append_array([v00, v10, v01, v01, v10, v11])
	return _arrays(verts, normals, indices)


func _build_line(points: PackedVector3Array, frames: Array[Basis]) -> Array:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var half := line_width * 0.5
	for i in points.size():
		var top := points[i] + frames[i].y * (radius + 0.002)
		verts.append(top - frames[i].x * half)
		verts.append(top + frames[i].x * half)
		normals.append(frames[i].y)
		normals.append(frames[i].y)
	for i in points.size() - 1:
		var l0 := i * 2
		indices.append_array([l0, l0 + 2, l0 + 1, l0 + 1, l0 + 2, l0 + 3])
	return _arrays(verts, normals, indices)


func _arrays(verts: PackedVector3Array, normals: PackedVector3Array, indices: PackedInt32Array) -> Array:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	return arrays


func _add_surface(mesh: ArrayMesh, arrays: Array, material: Material) -> void:
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(mesh.get_surface_count() - 1, material)
