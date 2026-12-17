class_name PlayerSounds
extends Node
## The player's own sounds (4.10), a helper of the Sfx autoload. Finds the player when it
## enters the tree (group "player") and listens to it: a swing on every attack (light,
## heavy for finishers and hard hits, a lash for cable moves), a whoosh on dodge, and soft
## steps while it walks on the floor, checked by a timer, not every frame.

## An attack this hard (knockback) or the last of a combo counts as heavy.
@export var heavy_knockback: float = 5.0
@export var swing_db: float = -6.0
@export var dodge_db: float = -6.0
@export var step_db: float = -16.0
## Steps: how often the timer looks, the slowest speed that steps, metres per step.
@export var step_check: float = 0.05
@export var step_min_speed: float = 0.8
@export var stride: float = 1.6

var player: CharacterBody3D
var _sfx: Node
var _walked: float = 0.0
var _timer: Timer


func _ready() -> void:
	_sfx = get_parent()
	_timer = Timer.new()
	_timer.wait_time = step_check
	_timer.process_mode = Node.PROCESS_MODE_PAUSABLE  # Sfx runs always; steps stop on pause
	_timer.timeout.connect(_check_step)
	add_child(_timer)
	get_tree().node_added.connect(_on_node_added)


func _on_node_added(node: Node) -> void:
	if node.is_in_group(&"player") and node is CharacterBody3D:
		if node.is_node_ready():
			_hook(node)
		else:
			node.ready.connect(_hook.bind(node), CONNECT_ONE_SHOT)


func _hook(body: CharacterBody3D) -> void:
	player = body
	var combat := body.get_node_or_null(^"PlayerCombat")
	if combat and combat.has_signal(&"attack_started"):
		combat.attack_started.connect(_on_attack_started)
	var machine := body.get_node_or_null(^"StateMachine") as StateMachine
	if machine:
		machine.state_changed.connect(_on_state_changed)
	body.tree_exiting.connect(_unhook, CONNECT_ONE_SHOT)
	_walked = 0.0
	_timer.start()


func _unhook() -> void:
	player = null
	_timer.stop()


## Which swing an attack makes: &"lash", &"swing_heavy" or &"swing_light".
func swing_for(attack: AttackData) -> StringName:
	if attack.cable_move != AttackData.CableMove.NONE:
		return &"lash"
	if attack.knockback >= heavy_knockback or attack.next_attack == null:
		return &"swing_heavy"
	return &"swing_light"


func _on_attack_started(attack: AttackData) -> void:
	_sfx.play(swing_for(attack), null, swing_db)


func _on_state_changed(_from: StringName, to: StringName) -> void:
	if to == &"Dodge":
		_sfx.play(&"dodge", null, dodge_db)


## Adds up the ground covered since the last check; a stride's worth makes a step.
func _check_step() -> void:
	if player == null or not is_instance_valid(player) or not player.is_on_floor():
		return
	var speed := Vector2(player.velocity.x, player.velocity.z).length()
	if speed < step_min_speed:
		_walked = stride * 0.5  # the first step after standing comes quickly
		return
	_walked += speed * step_check
	if _walked >= stride:
		_walked = 0.0
		_sfx.play(&"step", null, step_db)
