## Mirrored AM packets above the ASCII pass, anchored to the five Network mast tips.
extends Node2D

const Sparks := preload("res://world/props/network_antenna_sparks.gd")
const SAMPLES_PER_CYCLE := 12
const PROFILE_UNITS_PER_METRE := 100.0
const SIDES := [-1.0, 1.0]

@export_group("Transmission")
@export_range(0.1, 5.0, 0.05) var interval: float = 2.5
@export var stagger: float = 0.5
@export_range(0.1, 5.0, 0.05) var lifetime: float = 1.8
@export var reach: float = 4.0
@export_range(0.1, 4.0, 0.1) var packet_length: float = 2.0
@export_group("Waveform")
@export_range(1, 20) var carrier_cycles: int = 12
@export_range(1, 5) var envelope_cycles: int = 2
@export var amplitude: float = 0.32
@export var core := Color("ff363d")
@export var glow := Color("ff101b3d")
@export var line_width: float = 3.0
@export var glow_width: float = 8.0

@onready var _source: Node3D = $"../.."
var _tips := PackedVector3Array()
var _clear := PackedByteArray()
var _shapes: Array[PackedVector2Array] = []
var _ray := PhysicsRayQueryParameters3D.create(Vector3.ZERO, Vector3.ZERO, Sparks.BLOCKERS)
var elapsed: float = 0.0


func _ready() -> void:
	process_priority = 100
	stop()


func add_tip(at: Vector3) -> void:
	_tips.append(at)
	_clear.append(0)


func start() -> void:
	if _shapes.is_empty():
		_build_packet()
	elapsed = 0.0
	set_process(true)
	set_physics_process(true)


func stop() -> void:
	hide()
	set_process(false)
	set_physics_process(false)
	_clear.fill(0)


func _build_packet() -> void:
	# Cache partial strokes too: the leading edge emerges from the tip before detaching.
	var samples := carrier_cycles * SAMPLES_PER_CYCLE
	var shape := PackedVector2Array()
	for j in samples + 1:
		var u := float(j) / samples
		var envelope := 0.56 - 0.44 * cos(TAU * envelope_cycles * u)
		var height := amplitude * envelope * sin(TAU * carrier_cycles * u)
		# Keep antialiased strokes near pixel scale at the default camera distance.
		shape.append(Vector2((u - 1.0) * packet_length, height) * PROFILE_UNITS_PER_METRE)
	for j in samples + 1:
		_shapes.append(shape.slice(samples - j))


func packet_age(index: int) -> float:
	var age := elapsed - index * stagger
	return fmod(age, interval) if age >= 0.0 else age


func _physics_process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	_clear.fill(0)
	if not camera or not _source.is_visible_in_tree():
		return
	var space := camera.get_world_3d().direct_space_state
	for i in _tips.size():
		var age := packet_age(i)
		if age < 0.0 or age >= lifetime or not camera.is_position_in_frustum(_tips[i]):
			continue
		_ray.from = camera.project_ray_origin(camera.unproject_position(_tips[i]))
		_ray.to = _tips[i]
		if space.intersect_ray(_ray).is_empty():
			_clear[i] = 1


func _process(delta: float) -> void:
	elapsed += delta
	visible = _clear.has(1)
	if visible:
		queue_redraw()


func _draw() -> void:
	var camera := get_viewport().get_camera_3d()
	if not camera:
		return
	for i in _tips.size():
		var age := packet_age(i)
		if not _clear[i] or age < 0.0 or age >= lifetime:
			continue
		var origin := camera.unproject_position(_tips[i])
		var right := camera.unproject_position(_tips[i] + camera.global_basis.x)
		var pixels := origin.distance_to(right)
		if pixels > 0.0:
			_draw_pair(origin, pixels, age / lifetime)


func _draw_pair(origin: Vector2, pixels: float, progress: float) -> void:
	var front := reach * progress
	var samples := _shapes.size() - 1
	var count := mini(samples, floori(samples * front / packet_length))
	if count < 1:
		return
	var fade := 1.0 - smoothstep(0.62, 1.0, progress)
	# Scale distances with the camera, but keep the two strokes readable at any zoom.
	var zoom := pixels / PROFILE_UNITS_PER_METRE
	for side: float in SIDES:
		var head := origin + Vector2.RIGHT * (side * front * pixels)
		draw_set_transform(head, 0.0, Vector2(side, 1.0) * zoom)
		draw_polyline(_shapes[count], Color(glow, glow.a * fade), glow_width / zoom, true)
		draw_polyline(_shapes[count], Color(core, core.a * fade), line_width / zoom, true)
