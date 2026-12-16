class_name ArchiveSpire
extends Node3D
## Storage landmark: a tall hard-disk stack. Platters spin and wobble while the region is broken, the read arm seeks between them; after the repair the platters run true.

## Region whose repair calms the spire (Events.region_repaired).
@export var region_id: StringName = &"storage"
## Platter spin, radians per second.
@export var spin_speed: float = 0.8
## Largest platter tilt while broken, in degrees.
@export var wobble_degrees: float = 7.0
## How far the read arm swings to either side, in degrees.
@export var arm_sweep_degrees: float = 22.0
## Seconds between two arm seeks.
@export var arm_seek_seconds: float = 1.1
## Seconds the platters take to settle after the repair.
@export var settle_seconds: float = 2.5

@onready var _platters: Array[Node] = $Platters.get_children()
@onready var _arm: Node3D = $Arm

## 1 = broken (full wobble), 0 = repaired.
var _wobble: float = 1.0
var _time: float = 0.0
var _seek_left: float = 0.0
var _arm_target: float = 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	Events.region_repaired.connect(_on_region_repaired)


func _process(delta: float) -> void:
	_time += delta
	var tilt := deg_to_rad(wobble_degrees) * _wobble
	for i in _platters.size():
		var platter := _platters[i] as Node3D
		# Each platter wobbles on its own phase, so the stack looks out of true.
		platter.rotation = Vector3(
			tilt * sin(_time * 1.7 + i * 1.3),
			_time * spin_speed * (1.0 + 0.15 * i),
			tilt * cos(_time * 1.3 + i * 0.9))
	_seek_left -= delta
	if _seek_left <= 0.0:
		_seek_left = arm_seek_seconds
		_arm_target = deg_to_rad(_rng.randf_range(-arm_sweep_degrees, arm_sweep_degrees))
	# Fast move toward the new track, then hold: reads like a disk head seeking.
	_arm.rotation.y = lerp_angle(_arm.rotation.y, _arm_target, minf(1.0, delta * 12.0))


func _on_region_repaired(id: StringName) -> void:
	if id != region_id:
		return
	create_tween().tween_property(self, "_wobble", 0.0, settle_seconds)
