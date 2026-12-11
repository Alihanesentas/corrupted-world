extends Node3D
## Player test (4.1): the real player in y's greybox map, with the walk test
## camera until the real camera rig (4.2) exists. Falling off the map resets.

@onready var _world: Node3D = $World
@onready var _player: Player = $Player

var _start := Vector3.ZERO


func _ready() -> void:
	_start = (_world.get_node("Navigation/Hub/Markers/PlayerStart") as Node3D).global_position
	_player.global_position = _start
	_world.get_node("GreyboxPreview/PlayerReference").visible = false


func _physics_process(_delta: float) -> void:
	if _player.global_position.y < -10.0:
		_player.global_position = _start
		_player.velocity = Vector3.ZERO
