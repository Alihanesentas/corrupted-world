extends Node3D
## Player test (4.1, 4.2, 4.5, 4.9): the real player and camera rig in y's greybox
## map, with training dummies in front of the start, two checkpoints beside it and
## a pushable block behind it (4.8).
## F4 (debug_kill) kills the player to try death and respawn; falling off the map
## is a death too (PlayerLife).

@onready var _world: Node3D = $World
@onready var _player: Player = $Player
@onready var _dummies: Node3D = $Dummies
@onready var _checkpoints: Node3D = $Checkpoints
@onready var _props: Node3D = $Props

var _start := Vector3.ZERO


func _ready() -> void:
	_start = (_world.get_node("Navigation/Hub/Markers/PlayerStart") as Node3D).global_position
	_player.global_position = _start
	_dummies.global_position = _start  # dummies sit just up-screen of the start
	_checkpoints.global_position = _start
	_props.global_position = _start
	_world.get_node("GreyboxPreview/PlayerReference").visible = false


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("debug_kill"):
		_player.health.kill()
