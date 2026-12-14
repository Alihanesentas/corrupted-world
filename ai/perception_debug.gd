class_name PerceptionDebug
extends Node3D
## Draws a Perception's sight cone, hearing circle and last heard spot (debug builds only).
## The cone's colour follows the state: grey calm, yellow suspicious, red alerted.
## Geometry is built once; colours change only when Perception sends a signal.

@export var calm_color: Color = Color(0.7, 0.7, 0.7)
@export var suspicious_color: Color = Color(1.0, 0.8, 0.1)
@export var alerted_color: Color = Color(1.0, 0.2, 0.15)
@export var hearing_color: Color = Color(0.3, 0.8, 1.0, 0.6)
## Line segments for the cone's arc and the hearing circle.
@export var arc_segments: int = 32

## Set by Perception before adding this node; otherwise the parent.
var perception: Perception

var _cone_material: StandardMaterial3D
var _marker: MeshInstance3D


func _ready() -> void:
	if perception == null:
		perception = get_parent() as Perception
	_cone_material = _line_material(calm_color)
	add_child(_lines(_cone_points(), _cone_material))
	add_child(_lines(_circle_points(perception.hearing_radius), _line_material(hearing_color)))
	_marker = _make_marker()
	add_child(_marker)
	perception.suspicion_changed.connect(_on_state_changed.unbind(1))
	perception.target_spotted.connect(_on_state_changed.unbind(1))
	perception.target_lost.connect(_on_state_changed.unbind(1))
	perception.noise_heard.connect(_on_noise_heard)


func _on_state_changed() -> void:
	if perception.is_alerted:
		_cone_material.albedo_color = alerted_color
	elif perception.suspicion > 0.0:
		_cone_material.albedo_color = suspicious_color
	else:
		_cone_material.albedo_color = calm_color


func _on_noise_heard(noise_position: Vector3, _source: Node3D) -> void:
	_marker.global_position = noise_position
	_marker.visible = true


## Two edges from the eye plus the arc at sight_range, looking along -Z.
func _cone_points() -> PackedVector3Array:
	var half := deg_to_rad(perception.sight_angle_deg * 0.5)
	var r := perception.sight_range
	var points := PackedVector3Array()
	points.append_array([Vector3.ZERO, _dir(-half) * r, Vector3.ZERO, _dir(half) * r])
	for i in arc_segments:
		var a := lerpf(-half, half, float(i) / arc_segments)
		var b := lerpf(-half, half, float(i + 1) / arc_segments)
		points.append_array([_dir(a) * r, _dir(b) * r])
	return points


func _circle_points(r: float) -> PackedVector3Array:
	var points := PackedVector3Array()
	for i in arc_segments:
		var a := TAU * i / arc_segments
		var b := TAU * (i + 1) / arc_segments
		points.append_array([_dir(a) * r, _dir(b) * r])
	return points


## Direction on the floor plane, turned by angle from -Z.
func _dir(angle: float) -> Vector3:
	return Vector3(-sin(angle), 0.0, -cos(angle))


func _lines(points: PackedVector3Array, material: StandardMaterial3D) -> MeshInstance3D:
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_LINES, material)
	for p in points:
		mesh.surface_add_vertex(p)
	mesh.surface_end()
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


func _line_material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	# Seen through walls on purpose: this is a debug view.
	mat.no_depth_test = true
	mat.albedo_color = color
	return mat


## Small sphere left where the last sound was heard.
func _make_marker() -> MeshInstance3D:
	var sphere := SphereMesh.new()
	sphere.radius = 0.2
	sphere.height = 0.4
	sphere.material = _line_material(hearing_color)
	var node := MeshInstance3D.new()
	node.mesh = sphere
	node.top_level = true
	node.visible = false
	return node
