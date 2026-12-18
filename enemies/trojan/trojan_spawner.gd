extends Node3D
## Consume the fake file signal once, outside the physics query.

const TROJAN := preload("res://enemies/trojan/trojan.tscn")

@export var trigger: TrojanTrigger
@export var enemy_name: StringName = &"Trojan"
@export_range(-180.0, 180.0) var guard_yaw_degrees: float = 45.0


func _ready() -> void:
	trigger.triggered.connect(_spawn, CONNECT_ONE_SHOT | CONNECT_DEFERRED)


func _spawn(at: Vector3) -> void:
	var enemy := TROJAN.instantiate() as Trojan
	enemy.name = enemy_name
	enemy.guard_yaw = deg_to_rad(guard_yaw_degrees)
	enemy.position = to_local(at)
	add_child(enemy)
