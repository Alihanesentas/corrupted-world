@tool
extends Node3D
## Static Memory wiring in room coordinates. Each group shares one two-surface mesh.

const CABLE := preload("res://world/props/cable.tscn")
const GREEN_BODY := preload("res://world/props/materials/memory/memory_cable_body.tres")
const GREEN_LINE := preload("res://world/props/materials/memory/memory_cable_line.tres")
const CYAN_BODY := preload("res://world/props/materials/storage_rack_cable.tres")
const CYAN_LINE := preload("res://world/props/materials/storage_rack_line.tres")

# Match Storage's floor and rack links, including the stripe width.
const FLOOR_RADIUS := 0.036
const LINK_RADIUS := 0.05
const FLOOR_Y := 0.052
enum Colour { GREEN, CYAN }


func _ready() -> void:
	# One long and one short run on each wall. Leave the south entrance and east switch clear.
	_group(_loop(6.0, 1.1, 0.66, 1.35), FLOOR_RADIUS, Colour.GREEN, [
		_anchor(8.3, -20.01, 0), _anchor(-20.01, 15.1, 90),
		_anchor(20.01, -12.5, -90), _anchor(14.1, 20.01, 180),
	])
	_group(_loop(4.0, 0.47, 1.25, 1.05), FLOOR_RADIUS, Colour.CYAN, [
		_anchor(-13.8, -20.01, 0), _anchor(-20.01, 6.5, 90),
		_anchor(20.01, 1.3, -90), _anchor(-8.6, 20.01, 180),
	])

	# Six short loops plug into the 0.4 m socket bases, below the gold contacts.
	_group(_loop(3.6, 0.28, 0.19, 0.88), FLOOR_RADIUS, Colour.GREEN, [
		_anchor(-7.44, -3.3, -90), _anchor(7.44, 14.8, 90), _anchor(-13.56, 2.7, 90),
	])
	_group(_loop(2.9, 0.16, 0.31, 0.72), FLOOR_RADIUS, Colour.CYAN, [
		_anchor(7.44, 0.35, 90), _anchor(-7.44, 9.2, -90), _anchor(13.56, 12.8, -90),
	])
	# Bridge the two rows at the inner boards, above the cross aisle.
	var bridge := _span(4.1, 2.95, 2.81)
	_group(bridge, LINK_RADIUS, Colour.GREEN, [_anchor(-7, 3.95, -90)])
	_group(bridge, LINK_RADIUS, Colour.CYAN, [_anchor(7, 3.95, -90)])

	# Two north feeds and four side feeds from the wall caps to the tops of the boards.
	_group(_span(16.35, 3.46, 2.82), LINK_RADIUS, Colour.GREEN, [
		_anchor(-7, -20.01, -90), _anchor(7, -20.01, -90),
	])
	var side := _span(5.86, 3.46, 2.85)
	_group(side, LINK_RADIUS, Colour.GREEN, [
		_anchor(-20.01, 9.45, 0), _anchor(20.01, 9.45, 180),
	])
	_group(side, LINK_RADIUS, Colour.CYAN, [
		_anchor(-20.01, -2.65, 0), _anchor(20.01, -2.65, 180),
	])


## Local +X runs along the cable, +Z points out of the wall or socket.
func _anchor(x: float, z: float, yaw: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), Vector3(x, 0, z))


func _loop(length: float, start_y: float, end_y: float, slack: float) -> Curve3D:
	var path := Curve3D.new()
	path.bake_interval = 0.02
	var bend := Vector3(length * 0.09, 0, slack * 0.12)
	var along := Vector3(length * 0.13, 0, 0)
	# Horizontal tangents keep the slack on the floor without dipping through it.
	path.add_point(Vector3(0, start_y, 0), Vector3.ZERO, Vector3(0, 0, slack * 0.38))
	path.add_point(Vector3(length * 0.09, FLOOR_Y, slack * 0.66), -bend, bend)
	path.add_point(Vector3(length * 0.39, FLOOR_Y, slack), -along, along)
	path.add_point(Vector3(length * 0.77, FLOOR_Y, slack * 0.58), -along, along)
	path.add_point(Vector3(length * 0.94, FLOOR_Y, slack * 0.62), -bend, bend)
	path.add_point(Vector3(length, end_y, 0), Vector3(0, 0, slack * 0.39))
	return path


func _span(length: float, start_y: float, low_y: float) -> Curve3D:
	var path := Curve3D.new()
	path.bake_interval = 0.03
	var tangent := Vector3(length * 0.16, 0, 0)
	path.add_point(Vector3(0, start_y, 0), Vector3.ZERO, Vector3(tangent.x, low_y - start_y, 0))
	path.add_point(Vector3(length * 0.58, low_y, 0), -tangent, tangent)
	path.add_point(Vector3(length, 2.95, 0), Vector3(-tangent.x, low_y - 2.95, 0))
	return path


func _group(path: Curve3D, radius: float, colour: Colour, anchors: Array[Transform3D]) -> void:
	var cable := CABLE.instantiate() as PropCableMesh
	cable.curve = path
	cable.radius = radius
	cable.line_width = radius * 0.94
	cable.step = 0.08 if radius == FLOOR_RADIUS else 0.16
	cable.body_material = GREEN_BODY if colour == Colour.GREEN else CYAN_BODY
	cable.line_material = GREEN_LINE if colour == Colour.GREEN else CYAN_LINE
	add_child(cable, false, Node.INTERNAL_MODE_FRONT)
	var batch := RepeatMesh.new()
	batch.mesh = (cable.get_child(0, true) as MeshInstance3D).mesh
	batch.transforms = anchors
	cable.free()
	add_child(batch, false, Node.INTERNAL_MODE_FRONT)
