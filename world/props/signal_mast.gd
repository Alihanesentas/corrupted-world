@tool
class_name SignalMast
extends Node3D
## Network signal mast: base, mast, rings and a dish (Body, tagged for the ASCII
## pass) plus a lamp and three mast strips (Glow, own material glyphs). Visual only.

@export var lit: bool = true:
	set(value):
		lit = value
		_rebuild()
@export_range(0, 6) var ring_count: int = 2:
	set(value):
		ring_count = value
		_rebuild()
@export_range(2.0, 8.0, 0.1, "suffix:m") var mast_height: float = 4.0:
	set(value):
		mast_height = value
		_rebuild()
## Widest radius of the base; keep it inside the collider it stands in.
@export_range(0.3, 1.5, 0.05, "suffix:m") var base_radius: float = 0.9:
	set(value):
		base_radius = value
		_rebuild()
@export var body_material: Material
@export var dead_body_material: Material
@export var glow_material: Material
@export var dead_glow_material: Material

@onready var _body: Node3D = $Body
@onready var _glow: Node3D = $Glow


func _ready() -> void:
	_rebuild()


func _rebuild() -> void:
	if not is_node_ready():
		return
	for holder: Node3D in [_body, _glow]:
		for child in holder.get_children(true):
			if child is MeshInstance3D:
				child.queue_free()
	var body_mat := body_material if lit else dead_body_material
	var glow_mat := glow_material if lit else dead_glow_material
	var top := mast_height

	_add(_body, _cylinder(base_radius * 0.75, base_radius, 0.35), Vector3(0, 0.175, 0), body_mat)
	_add(_body, _cylinder(0.42, 0.48, 0.25), Vector3(0, 0.475, 0), body_mat)
	_add(_body, _cylinder(0.12, 0.18, top - 0.6), Vector3(0, 0.6 + (top - 0.6) / 2.0, 0), body_mat)
	for i in ring_count:
		var y := lerpf(1.4, top - 1.0, (i + 1.0) / (ring_count + 1.0))
		_add(_body, _torus(0.5, 0.58), Vector3(0, y, 0), body_mat)
	var dish := _add(_body, _cylinder(0.55, 0.12, 0.3), Vector3(0.3, top - 0.7, 0), body_mat)
	dish.rotation_degrees = Vector3(0, 0, -60)

	_add(_glow, _cylinder(0.11, 0.11, 0.3), Vector3(0, top + 0.15, 0), glow_mat)
	var strip := BoxMesh.new()
	strip.size = Vector3(0.04, top - 1.6, 0.04)
	for i in 3:
		var angle := TAU * i / 3.0
		var at := Vector3(cos(angle), 0, sin(angle)) * 0.19
		_add(_glow, strip, at + Vector3(0, 0.8 + (top - 1.6) / 2.0, 0), glow_mat)


func _add(holder: Node3D, mesh: Mesh, at: Vector3, material: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	part.material_override = material
	# Internal: rebuilt on load, never saved into the scene.
	holder.add_child(part, false, Node.INTERNAL_MODE_BACK)
	return part


func _cylinder(top_radius: float, bottom_radius: float, height: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top_radius
	c.bottom_radius = bottom_radius
	c.height = height
	c.radial_segments = 12
	c.rings = 1
	return c


func _torus(inner: float, outer: float) -> TorusMesh:
	var t := TorusMesh.new()
	t.inner_radius = inner
	t.outer_radius = outer
	t.rings = 24
	t.ring_segments = 6
	return t
