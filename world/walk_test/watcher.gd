extends Node3D
## Walk test stand-in enemy for Perception (5.1): sweeps its head left and right and stops
## while it has noticed the player, so walking out of the cone shows target_lost. Not the Bug (5.4).

## Half of the sweep in degrees, either side of the facing it starts with.
@export var sweep_deg: float = 60.0
## Sweep speed in radians of the sine wave per second (0.6 = about 10 s per full sweep).
@export var sweep_speed: float = 0.6

@onready var perception: Perception = $Perception

var _base_yaw: float = 0.0
var _time: float = 0.0


func _ready() -> void:
	_base_yaw = rotation.y


## Called by walk_test.gd after it moves the watcher, so the sweep centres on the new facing.
func set_base_yaw(yaw: float) -> void:
	_base_yaw = yaw
	rotation.y = yaw


func _physics_process(delta: float) -> void:
	if perception.is_alerted:
		return
	_time += delta
	rotation.y = _base_yaw + deg_to_rad(sweep_deg) * sin(_time * sweep_speed)
