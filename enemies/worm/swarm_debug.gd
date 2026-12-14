class_name SwarmDebug
extends Node3D
## Debug drawing for WormSwarm: a small yellow ball on each place in the surround ring.
## Added by the swarm only when its debug_draw is on (debug builds only).

const _COLOR := Color(1.0, 0.8, 0.2)
const _LIFT := 0.2

var _balls: Array[MeshInstance3D] = []


func show_places(places: Array[Vector3]) -> void:
	while _balls.size() < places.size():
		_balls.append(_make_ball())
	for i in _balls.size():
		_balls[i].visible = i < places.size()
		if i < places.size():
			_balls[i].global_position = places[i] + Vector3.UP * _LIFT


func clear() -> void:
	for b in _balls:
		b.visible = false


func _make_ball() -> MeshInstance3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = _COLOR
	var mesh := SphereMesh.new()
	mesh.radius = 0.15
	mesh.height = 0.3
	mesh.material = mat
	var ball := MeshInstance3D.new()
	ball.mesh = mesh
	ball.top_level = true
	add_child(ball)
	return ball
