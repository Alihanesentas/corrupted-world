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
	&"Dead": &"Death",
}

@export var player: Player
@export var state_machine: StateMachine
@export var health: HealthComponent
@export var animation_tree: AnimationTree
@export var combat: PlayerCombat
## Plays the moves of a takedown (4.14). Optional.
@export var takedown: PlayerTakedown
## Seconds the locomotion blend takes to catch up with the speed (higher = softer).
@export var blend_smoothing: float = 0.15

var _blend_speed: float = 0.0
## Hits alternate between two tree slots so each one cross-fades from the last.
var _attack_slot: StringName = &"AttackB"


func _ready() -> void:
	_fit_dodge_to_duration()
	state_machine.state_changed.connect(_on_state_changed)
	health.damaged.connect(_on_damaged)
	combat.attack_started.connect(_on_attack_started)
	if takedown:
		takedown.beat_started.connect(_on_beat_started)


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
	if to == &"Attack" or to == &"Takedown":
		return  # the hit or the takedown move picks the clip
	var anim: StringName = STATE_TO_ANIM.get(to, &"Locomotion")
	# Landing without input plays Land; it auto-advances to Locomotion.
	# Landing while running skips it so the legs keep going.
	if from == &"Fall" and to == &"Idle":
		anim = &"Land"
	animation_tree.set(&"parameters/Body/transition_request", anim)


func _on_damaged(current_hp: int, _max_hp: int) -> void:
	if current_hp <= 0:
		return  # the Dead state plays Death instead of the flinch
	animation_tree.set(&"parameters/Hit/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


## A hit plays its clip, faster after a dodge.
func _on_attack_started(attack: AttackData) -> void:
	play_clip(attack.animation, attack.duration / combat.time_scale, attack.clip_end)


func _on_beat_started(beat: TakedownBeat) -> void:
	play_clip(beat.animation, beat.duration, beat.clip_end)


## Puts a clip into the free attack slot, fitted to `seconds`; the two slots
## alternate so each clip cross-fades from the last. With clip_end the timeline
## is made longer, so only the first clip_end seconds play before the next.
func play_clip(animation: StringName, seconds: float, clip_end: float = 0.0) -> void:
	_attack_slot = &"AttackA" if _attack_slot == &"AttackB" else &"AttackB"
	var tree := animation_tree.tree_root as AnimationNodeBlendTree
	var clip := tree.get_node(_attack_slot) as AnimationNodeAnimation
	clip.animation = animation
	clip.timeline_length = seconds
	var source := animation_tree.get_animation(animation)
	if clip_end > 0.0 and source and clip_end < source.length:
		clip.timeline_length = seconds * source.length / clip_end
	animation_tree.set(&"parameters/Body/transition_request", _attack_slot)
