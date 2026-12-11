class_name PlayerAnimator
extends Node
## Drives the player's AnimationTree from the StateMachine and the body's speed.
## States never touch animation; this node only listens and mirrors.

## Which Body input each player state shows. Idle and Move share the
## locomotion blend, speed picks the clip.
const STATE_TO_ANIM: Dictionary[StringName, StringName] = {
	&"Idle": &"Locomotion",
	&"Move": &"Locomotion",
	&"Jump": &"JumpStart",
	&"Fall": &"Air",
	&"Dodge": &"Dodge",
}

@export var player: Player
@export var state_machine: StateMachine
@export var health: HealthComponent
@export var animation_tree: AnimationTree
## Seconds the locomotion blend takes to catch up with the speed (higher = softer).
@export var blend_smoothing: float = 0.15

var _blend_speed: float = 0.0


func _ready() -> void:
	_fit_dodge_to_duration()
	state_machine.state_changed.connect(_on_state_changed)
	health.damaged.connect(_on_damaged)


func _physics_process(delta: float) -> void:
	# Real horizontal speed, eased so a quick start does not snap Idle to Jog.
	var speed := Vector2(player.velocity.x, player.velocity.z).length()
	_blend_speed = lerpf(_blend_speed, speed, 1.0 - exp(-delta / blend_smoothing))
	animation_tree.set(&"parameters/Locomotion/blend_position", _blend_speed)


## The Body input currently shown (for tests and the debug label).
func current_anim() -> StringName:
	return animation_tree.get(&"parameters/Body/current_state")


## Roll is stretched to the dodge length, so tuning dodge_duration keeps them in step.
func _fit_dodge_to_duration() -> void:
	var tree := animation_tree.tree_root as AnimationNodeBlendTree
	var dodge := tree.get_node(&"Dodge") as AnimationNodeAnimation
	dodge.timeline_length = player.dodge_duration


func _on_state_changed(from: StringName, to: StringName) -> void:
	var anim: StringName = STATE_TO_ANIM.get(to, &"Locomotion")
	# Landing without input plays Land; it auto-advances to Locomotion.
	# Landing while running skips it so the legs keep going.
	if from == &"Fall" and to == &"Idle":
		anim = &"Land"
	animation_tree.set(&"parameters/Body/transition_request", anim)


func _on_damaged(_current_hp: int, _max_hp: int) -> void:
	animation_tree.set(&"parameters/Hit/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
