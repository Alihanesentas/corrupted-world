@tool
class_name CoreHeart
extends Node3D
## Core landmark (1.7): the system's heart drawn on the arena floor, rings of short glowing
## segments around the centre and traces running out to the wall, like a processor die. While
## the Virus lives the rings turn against each other and the light flickers rust red; restore()
## (BossArena, after the boss dies) stops them and fades the light to a calm pale grey: the
## "Core repaired" moment. Visual only, no collision. One MultiMesh per ring, built at load time.

## Radius of each ring in metres, centre outwards.
@export var ring_radii: PackedFloat32Array = [2.6, 5.4, 9.6, 13.2]:
	set(value):
		ring_radii = value
		_rebuild()
## Segments per ring; each ring gets the same count, so outer segments are longer.
@export var segments: int = 18:
	set(value):
		segments = value
		_rebuild()
## Share of each segment's arc that is lit (the rest is the gap between segments).
@export_range(0.1, 1.0, 0.05) var fill: float = 0.62:
	set(value):
		fill = value
		_rebuild()
## Width (across the ring) and height of a segment, in metres.
@export var segment_section: Vector2 = Vector2(0.35, 0.05):
	set(value):
		segment_section = value
		_rebuild()
## Straight traces from the inner ring out to this radius (the wall); they do not turn.
@export var traces: int = 8:
	set(value):
		traces = value
		_rebuild()
@export var trace_end: float = 14.8:
	set(value):
		trace_end = value
		_rebuild()
## Turn speed of the rings while sick, radians per second; every other ring turns back.
@export var spin_speed: float = 0.18
## How much the glow flickers while sick (0 = steady).
@export_range(0.0, 1.0, 0.05) var flicker: float = 0.45
## Material of the rings and traces while the Virus lives (its emission is animated on a copy).
@export var sick_material: StandardMaterial3D:
	set(value):
		sick_material = value
		_rebuild()
## Colour and glow after restore().
@export var calm_colour: Color = Color(0.66, 0.68, 0.69)
@export_range(0.0, 8.0, 0.1) var calm_energy: float = 1.2
## Real seconds the rings take to settle.
@export_range(0.1, 10.0, 0.1) var settle_seconds: float = 2.5

var _rings: Array[MultiMeshInstance3D] = []
var _traces: MultiMeshInstance3D
var _material: StandardMaterial3D
var _base_energy: float = 1.0
## 1 = sick (spinning, flickering), 0 = restored.
var _sickness: float = 1.0
var _time: float = 0.0


func _ready() -> void:
	_rebuild()


func is_restored() -> bool:
	return _sickness <= 0.0


## The boss is dead: the rings stop and the light calms. Real seconds, so the finale's slow
## motion does not stretch it.
func restore() -> void:
	if _material == null:
		return
	var tween := create_tween().set_ignore_time_scale().set_parallel()
	tween.tween_property(self, ^"_sickness", 0.0, settle_seconds)
	tween.tween_property(_material, ^"emission", calm_colour, settle_seconds)
	tween.tween_property(_material, ^"albedo_color", calm_colour, settle_seconds)
	tween.tween_property(self, ^"_base_energy", calm_energy, settle_seconds)


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or _material == null:
		return
	_time += delta
	for i in _rings.size():
		var dir := 1.0 if i % 2 == 0 else -1.0
		_rings[i].rotation.y += dir * spin_speed * _sickness * delta * (1.0 + 0.3 * i)
	# Two sines out of step read as an unsteady signal rather than a smooth pulse.
	var wobble := 0.5 + 0.25 * sin(_time * 7.3) + 0.25 * sin(_time * 2.1 + 1.0)
	_material.emission_energy_multiplier = _base_energy * (1.0 - flicker * _sickness * wobble)


func _rebuild() -> void:
	if not is_inside_tree():
		return
	for ring in _rings:
		ring.queue_free()
	_rings.clear()
	if _traces:
		_traces.queue_free()
		_traces = null
	if sick_material == null or segments < 1:
		return
	_material = sick_material.duplicate() as StandardMaterial3D
	_base_energy = _material.emission_energy_multiplier
	for radius in ring_radii:
		_rings.append(_make_ring(radius))
	if traces > 0 and not ring_radii.is_empty():
		_traces = _make_traces(ring_radii[0])


## Each trace starts at the inner ring, half a step between two segments, and runs straight out.
func _make_traces(start: float) -> MultiMeshInstance3D:
	var length := trace_end - start
	var box := BoxMesh.new()
	box.size = Vector3(length, segment_section.y, segment_section.x * 0.5)
	box.material = _material
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = box
	mm.instance_count = traces
	for i in traces:
		var angle := TAU * (i + 0.5) / traces
		var out := Vector3(cos(angle), 0.0, sin(angle))
		var origin := out * (start + length * 0.5) + Vector3.UP * segment_section.y * 0.25
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, -angle), origin))
	return _add_multimesh(mm)


func _make_ring(radius: float) -> MultiMeshInstance3D:
	var arc := TAU / segments
	var box := BoxMesh.new()
	box.size = Vector3(radius * arc * fill, segment_section.y, segment_section.x)
	box.material = _material
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = box
	mm.instance_count = segments
	for i in segments:
		var angle := arc * i
		# The box's long side (x) lies along the ring's tangent.
		var basis := Basis(Vector3.UP, PI * 0.5 - angle)
		var origin := Vector3(cos(angle), 0.0, sin(angle)) * radius
		mm.set_instance_transform(i, Transform3D(basis, origin + Vector3.UP * segment_section.y * 0.5))
	return _add_multimesh(mm)


func _add_multimesh(mm: MultiMesh) -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node
