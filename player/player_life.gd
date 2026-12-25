class_name PlayerLife
extends Node
## Death and respawn for the player (4.9). Reports HP changes and death on the
## Events bus, sends the body to the Dead state, and on respawn_requested puts
## it back at the last checkpoint (GameState) or, without one, where it started.
## Falling below fall_death_height counts as a death. GameState counts the lives.

@export var player: Player
## Seconds of i-frames after coming back, so a waiting enemy cannot kill at once.
@export var respawn_iframes: float = 1.5
## World height below which the player is out of the map and dies.
@export var fall_death_height: float = -40.0

var _start: Transform3D
var _start_known: bool = false


func _ready() -> void:
	if not player.is_node_ready():
		await player.ready  # children are ready first; player.health is set in its _ready
	player.health.damaged.connect(_on_damaged)
	player.health.died.connect(_on_died)
	player.health.healed.connect(_on_healed)
	Events.respawn_requested.connect(_on_respawn_requested)
	_announce_health.call_deferred()  # after every _ready, so the HUD hears it


func _physics_process(_delta: float) -> void:
	if not _start_known:  # first frame: the level has placed the player by now
		_start = player.global_transform
		_start_known = true
	if player.global_position.y < fall_death_height and not player.health.is_dead():
		player.health.kill()


func is_dead() -> bool:
	return player.health.is_dead()


## Moves the player to `at` (position and facing) with full HP, short i-frames and Idle.
func respawn(at: Transform3D) -> void:
	player.global_transform = Transform3D(at.basis.orthonormalized(), at.origin)
	player.velocity = Vector3.ZERO
	player.clear_knockback()
	player.state_machine.transition_to(&"Idle")  # before reset, so _on_healed has nothing to do
	player.health.reset()
	player.health.make_invulnerable(respawn_iframes)
	Events.player_respawned.emit(player.global_position)


func _announce_health() -> void:
	Events.player_health_changed.emit(player.health.current_hp, player.health.max_hp)


func _on_damaged(current_hp: int, max_hp: int) -> void:
	Events.player_damaged.emit(current_hp, max_hp)
	Events.player_health_changed.emit(current_hp, max_hp)


func _on_died() -> void:
	player.state_machine.transition_to(&"Dead")
	Events.player_died.emit()


## HP given back from elsewhere while lying dead (older test scenes reset health
## themselves): stand up where the body is.
func _on_healed(current_hp: int, max_hp: int) -> void:
	Events.player_health_changed.emit(current_hp, max_hp)
	if player.state_machine.get_current_name() == &"Dead" and not is_dead():
		player.state_machine.transition_to(&"Idle")
		Events.player_respawned.emit(player.global_position)


func _on_respawn_requested() -> void:
	if not is_dead():
		return
	respawn(GameState.respawn_transform if GameState.has_respawn_point else _start)
