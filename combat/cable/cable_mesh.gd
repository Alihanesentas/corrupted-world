class_name CableMesh
extends MeshInstance3D
## Draws a CableRope as a thin tube, rebuilt every frame from the rope's points:
## a ring of vertices around each point, joined to the next ring by quads.

@export var rope: CableRope
@export var radius: float = 0.04
## Vertices per ring (6 reads as round from the high camera).
@export_range(3, 16) var sides: int = 6
@export var material: Material

var _mesh := ImmediateMesh.new()


func _ready() -> void:
	top_level = true  # rope points are world space
	global_transform = Transform3D.IDENTITY
	mesh = _mesh
	extra_cull_margin = 16384.0  # the mesh moves every frame; never cull it by a stale box


func _process(_delta: float) -> void:
	_rebuild()


func _rebuild() -> void:
	_mesh.clear_surfaces()
	var points := rope.points
	if points.size() < 2:
		return
	var rings: Array[PackedVector3Array] = []
	for i in points.size():
		rings.append(_ring(points, i))
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, material)
	for i in points.size() - 1:
		var a := rings[i]
		var b := rings[i + 1]
		for s in sides:
			var n := (s + 1) % sides
			_quad(a[s], a[n], b[n], b[s], points[i], points[i + 1])
	_mesh.surface_end()


## Ring of vertices around point i, perpendicular to the cable there.
func _ring(points: PackedVector3Array, i: int) -> PackedVector3Array:
	var ahead := points[mini(i + 1, points.size() - 1)]
	var behind := points[maxi(i - 1, 0)]
	var along := (ahead - behind).normalized()
	if along == Vector3.ZERO:
		along = Vector3.DOWN
	# Any vector not parallel to the cable gives the ring's two side axes.
	var helper := Vector3.UP if absf(along.dot(Vector3.UP)) < 0.9 else Vector3.RIGHT
	var side := along.cross(helper).normalized()
	var up := side.cross(along)
	var ring := PackedVector3Array()
	for s in sides:
		var angle := TAU * s / sides
		ring.append(points[i] + (side * cos(angle) + up * sin(angle)) * radius)
	return ring


## Two triangles; normals point away from the cable's centre line.
func _quad(a0: Vector3, a1: Vector3, b1: Vector3, b0: Vector3, ca: Vector3, cb: Vector3) -> void:
	for v in [[a0, ca], [b0, cb], [b1, cb], [a0, ca], [b1, cb], [a1, ca]]:
		_mesh.surface_set_normal((v[0] - v[1]).normalized())
		_mesh.surface_add_vertex(v[0])
