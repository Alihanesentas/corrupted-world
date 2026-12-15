extends Node3D
## The playable game (8.1): y's world with the player, camera rig, ASCII pass,
## HUD and inventory on top. Puts the player on the hub's PlayerStart marker and
## tells GameState the game is running. ASCII is on from the start (design).

@onready var _world: Node3D = $World
@onready var _player: Player = $Player


func _ready() -> void:
	var start := _world.get_node_or_null(^"Navigation/Hub/Markers/PlayerStart") as Node3D
	if start:
		_player.global_position = start.global_position
	var reference := _world.get_node_or_null(^"GreyboxPreview/PlayerReference") as Node3D
	if reference:
		reference.visible = false
	GameState.change_state(GameState.Phase.PLAYING)
