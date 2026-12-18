class_name Helper
extends CharacterBody3D
## The ally process (6.2): follows the player, guides, hides from danger and helps in fights.
## This node only holds the body, the shared numbers and the sensors; its states decide.

## The player freed it (Trapped -> Follow); it is with the player from now on.
signal joined

## Starts stuck among enemies (Trapped) instead of following: the one placed in Memory.
@export var starts_trapped: bool = false

@export_group("Follow")
## Stays about this far behind the player.
@export var follow_distance: float = 2.5
## Starts walking after the player once farther than this.
@export var follow_start_distance: float = 4.0
## Runs instead of walking once farther than this.
@export var run_distance: float = 8.0
@export var walk_speed: float = 2.5
## A little above the player's top speed (4.5 m/s, level-metrics), so it can catch up.
@export var run_speed: float = 5.0
## Farther than this (respawn, fell behind a door): it jumps to the player's side.
@export var teleport_distance: float = 30.0

@onready var navigation: EnemyNavigation = $EnemyNavigation
@onready var state_machine: StateMachine = $StateMachine
@onready var threat_sense: ThreatSense = $ThreatSense
@onready var hide_finder: HideSpotFinder = $HideSpotFinder
@onready var assist: AssistTracker = $AssistTracker
## Shows where it leads the player (Guide).
@onready var guide_label: Label3D = $GuideLabel
## The "[E] Free" spot the player uses to free it while Trapped.
@onready var join_interact: Interactable = $JoinInteract

## The player it helps. Found once when the scene starts.
var player: Node3D


func _ready() -> void:
	player = get_tree().get_first_node_in_group(&"player") as Node3D
	# The machine starts one step later (deferred), so this still picks its first state.
	if starts_trapped:
		state_machine.initial_state = $StateMachine/Trapped


## Where the current goal is (ObjectiveTracker.current_target), or null with no tracker or no
## goal. The Guide state leads the player here (12.19).
func goal_target() -> Node3D:
	var tracker := _tracker()
	if tracker == null:
		return null
	var target: Node3D = tracker.get(&"current_target")
	return target if is_instance_valid(target) else null


## The current goal's text ("Talk to the MEMORY expert"), "" with none.
func goal_text() -> String:
	var tracker := _tracker()
	return String(tracker.get(&"current_text")) if tracker else ""


## Is there an ObjectiveTracker to follow? Without one (test maps) it leads to GuideWaypoints.
func has_tracker() -> bool:
	return _tracker() != null


func _tracker() -> Node:
	return get_tree().get_first_node_in_group(&"objective_tracker")


## Flat distance to the player (height ignored, so ramps do not count).
func distance_to_player() -> float:
	if player == null:
		return INF
	var d := player.global_position - global_position
	d.y = 0.0
	return d.length()


## A point follow_distance behind the player, on the side the helper is on now.
func follow_point() -> Vector3:
	var away := global_position - player.global_position
	away.y = 0.0
	if away.length() < 0.01:
		away = Vector3.BACK
	return player.global_position + away.normalized() * follow_distance


## Puts the helper next to the player at once (after a respawn or when stuck far away).
func catch_up() -> void:
	navigation.stop()
	global_position = player.global_position + player.global_basis.z * follow_distance
	velocity = Vector3.ZERO
