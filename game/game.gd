extends Node3D
## The playable game (8.1): y's world with the player, camera rig, ASCII pass,
## HUD and inventory on top. Puts the player on the hub's PlayerStart marker and the Guide
## (6.3) on GuideSpot, and tells GameState the game is running. ASCII is on from the start
## (design). Objectives (ObjectiveTracker) feeds the HUD's goal line. The Helper (12.19) starts
## beside the player and leads it to the current goal when the player stands still. Experts
## (12.20) stand in Experts, just inside their region's door. Cinematics plays the intro on a
## new game and the outro after the boss (CinematicDirector).

@onready var _world: Node3D = $World
@onready var _player: Player = $Player
@onready var _guide: Guide = $Guide
@onready var _helper: Node3D = $Helper

## Where the Helper starts, next to the player's start.
@export var helper_offset: Vector3 = Vector3(1.5, 0.0, 1.5)


func _ready() -> void:
	var start := _world.get_node_or_null(^"Navigation/Hub/Markers/PlayerStart") as Node3D
	if start:
		_player.global_position = start.global_position
		_helper.global_position = start.global_position + helper_offset
	var guide_spot := _world.get_node_or_null(^"Navigation/Hub/Markers/GuideSpot") as Node3D
	if guide_spot:
		# Faces where the player starts, so the first thing the player sees is the Guide.
		_guide.place_at(guide_spot.global_position, start.global_position if start else Vector3.ZERO)
	var reference := _world.get_node_or_null(^"GreyboxPreview/PlayerReference") as Node3D
	if reference:
		reference.visible = false
	GameState.change_state(GameState.Phase.PLAYING)
	_play_intro.call_deferred()


## A new game from the menu opens on the intro cinematic (x, 19 Dec 2026); continue does not.
func _play_intro() -> void:
	if not GameState.pending_intro:
		return
	GameState.pending_intro = false
	var director := get_node_or_null(^"Cinematics") as CinematicDirector
	if director == null or not director.wants(director.intro):
		return
	GameState.change_state(GameState.Phase.INTRO)
	await director.play_intro()
	GameState.change_state(GameState.Phase.PLAYING)
