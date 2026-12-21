## Project the case's power sparks or GPU smoke above the ASCII pass.
extends CanvasLayer

const FaultOverlay := preload("res://world/interactables/network_pc_case/fault_overlay.gd")
const BLOCKERS := 1 | 2 | 4 | 8 | 256
const POWER := 0
const SMOKE := 2

@export var long_lead_metres: float = 6.0
@export_range(0.2, 1.0, 0.05) var lead_scale: float = 0.6
@export_range(10, 60) var spark_fps: int = 30
@export_range(1, 21) var lead_jets: int = 10
@export_range(0.0, 1.0, 0.01) var smoke_stagger: float = 0.3

@onready var _source: Node3D = get_parent() as Node3D
var _power_points := PackedVector3Array()
var _tips := PackedVector3Array()
var _points := PackedVector3Array()
var _sizes := PackedFloat32Array()
var _effects: Array[FaultOverlay] = []
var _stagger: float
var _elapsed: float = 0.0
var _until_refresh: float = 0.0


func _ready() -> void:
	process_priority = 100 # Follow the camera rig.
	stop()


func add_tip(at: Vector3) -> void:
	_tips.append(at)
	_power_points.append(at)
	_sizes.append(1.0)


func add_lead(lead: PropCableMesh) -> void:
	var length := lead.curve.get_baked_length()
	var count := 2 if length >= long_lead_metres else 1
	for i in count:
		var distance := length * (i + 1) / (count + 1)
		var at := lead.curve.sample_baked(distance, true) + Vector3.UP * lead.radius
		_power_points.append(lead.to_global(at))
		_sizes.append(lead_scale)


func start(kind: int = POWER) -> void:
	# Repeated combat updates must not restart the smoke animation.
	if not _effects.is_empty():
		return
	_points = _tips if kind == SMOKE else _power_points
	_stagger = smoke_stagger if kind == SMOKE else 0.17
	for i in _points.size():
		var effect := FaultOverlay.new()
		effect.kind = kind
		effect.elapsed = i * _stagger
		if kind == POWER and _sizes[i] < 1.0:
			effect.jet_count = lead_jets
		add_child(effect)
		_effects.append(effect)
	_elapsed = 0.0
	_until_refresh = 0.0
	show()
	set_physics_process(true)
	set_process(true)


func stop() -> void:
	hide()
	set_process(false)
	set_physics_process(false)
	for effect in _effects:
		effect.queue_free()
	_effects.clear()


func _physics_process(delta: float) -> void:
	_elapsed += delta
	_until_refresh -= delta
	if _until_refresh > 0.0:
		return
	_until_refresh = 1.0 / spark_fps
	var camera := get_viewport().get_camera_3d()
	visible = camera != null and _source.is_visible_in_tree()
	if not visible:
		return
	var space := camera.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(camera.global_position, Vector3.ZERO, BLOCKERS)
	for i in _effects.size():
		var effect := _effects[i]
		effect.elapsed = _elapsed + i * _stagger
		var at := _points[i]
		if not camera.is_position_in_frustum(at):
			effect.hide()
			continue
		ray.from = camera.project_ray_origin(camera.unproject_position(at))
		ray.to = at
		effect.visible = space.intersect_ray(ray).is_empty()
		if effect.visible:
			effect.queue_redraw()


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if not visible or not camera:
		return
	# The case's track() has a vent offset. Use the exact anchor and its pixel scale here.
	for i in _effects.size():
		var effect := _effects[i]
		if not effect.visible:
			continue
		var at := _points[i]
		effect.position = camera.unproject_position(at)
		var right := camera.unproject_position(at + camera.global_basis.x)
		var pixels := effect.position.distance_to(right)
		var size_factor := 1.0 if effect.kind == SMOKE else _sizes[i]
		effect.scale = Vector2.ONE * minf(effect.max_scale, pixels / 62.0) * size_factor
