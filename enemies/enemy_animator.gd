class_name EnemyAnimator
extends Node
## Plays an enemy's model clips from two inputs: how fast the body really moves
## (EnemyNavigation.get_speed) and which state the StateMachine is in.
## States never touch animation; this node only listens and mirrors (same idea as
## player/player_animator.gd). Shared by every enemy: clip names and speeds are set
## per scene in the Inspector. It builds its own AnimationTree at start, so the
## imported model scene stays untouched.
##
## Tree:  Locomotion (BlendSpace1D: Idle - Walk - Run by speed)
##          -> Speed (TimeScale: clip pace follows the real speed, so feet do not slide)
##          -> Action (Transition: Move / Attack / Hit / Death, cross-faded)

const MOVE := &"Move"
const ATTACK := &"Attack"
const HIT := &"Hit"
const DEATH := &"Death"

@export var navigation: EnemyNavigation
@export var state_machine: StateMachine
## The model holding the imported AnimationPlayer (e.g. BugModel).
@export var model: Node3D
## For the bite length (attack.duration). Can stay empty.
@export var enemy_data: EnemyData

@export_group("Clips")
## Names as the model's AnimationPlayer lists them. Empty = the enemy has no such clip.
@export var idle_clip: StringName
@export var walk_clip: StringName
## Empty: Walk is simply played faster at high speed.
@export var run_clip: StringName
@export var attack_clip: StringName
@export var hit_clip: StringName
## Empty: the model freezes on death (another node may tip it over).
@export var death_clip: StringName

@export_group("Speed")
## Below this speed (m/s) only Idle plays.
@export var idle_max_speed: float = 0.2
## Ground speed (m/s) of the Walk clip at normal pace: how fast a foot slides back
## while it touches the ground. The clip pace is body speed / this, so feet do not slide.
@export var walk_speed: float = 1.8
## Same for the Run clip.
@export var run_speed: float = 3.8
## Body speed (m/s) at which Walk is shown fully. 0 = walk_speed.
@export var walk_full_speed: float = 0.0
## Body speed (m/s) at which Run is shown fully. 0 = run_speed.
@export var run_full_speed: float = 0.0
## Seconds the shown speed takes to catch up with the real one (higher = softer).
@export var blend_smoothing: float = 0.12
## Limits of the clip pace, so a crawl or a knockback does not look silly.
@export var min_playback_scale: float = 0.5
@export var max_playback_scale: float = 2.5

@export_group("States")
## Seconds of cross-fade between Move, Attack, Hit and Death.
@export var blend_time: float = 0.15
@export var attack_state: StringName = &"Attack"
@export var hit_state: StringName = &"Hit"
@export var dead_state: StringName = &"Dead"
## Signal on the enemy that starts the bite. Empty: entering attack_state starts it.
## (A Worm dashes first inside its Attack state, so it waits for bite_started.)
@export var attack_signal: StringName
## Stretch the attack clip to attack.duration, so the bite looks like it lands
## when the hitbox opens.
@export var fit_attack_to_duration: bool = true

var animation_tree: AnimationTree
var _blend_speed: float = 0.0
var _dead: bool = false


func _ready() -> void:
	var player := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if player == null:
		push_warning("EnemyAnimator: no AnimationPlayer under %s" % model.name)
		return
	animation_tree = AnimationTree.new()
	animation_tree.name = "AnimationTree"
	animation_tree.tree_root = _build_tree()
	add_child(animation_tree)
	animation_tree.root_node = animation_tree.get_path_to(player.get_node(player.root_node))
	animation_tree.anim_player = animation_tree.get_path_to(player)
	animation_tree.active = true
	state_machine.state_changed.connect(_on_state_changed)
	if not attack_signal.is_empty():
		var body := navigation.get_parent()
		if body.has_signal(attack_signal):
			body.connect(attack_signal, _play.bind(ATTACK))
		else:
			push_warning("EnemyAnimator: %s has no signal %s" % [body.name, attack_signal])


func _physics_process(delta: float) -> void:
	if animation_tree == null or _dead:
		return
	# Real flat speed, eased so a sudden stop or start blends instead of snapping.
	var speed := navigation.get_speed()
	_blend_speed = lerpf(_blend_speed, speed, 1.0 - exp(-delta / blend_smoothing))
	animation_tree.set(&"parameters/Locomotion/blend_position", _blend_speed)
	animation_tree.set(&"parameters/Speed/scale", playback_scale(_blend_speed))


## Clip pace for a speed: body speed divided by the ground speed of the clip shown.
## Between full Walk and full Run that ground speed blends the same way the clips do.
func playback_scale(speed: float) -> float:
	if speed <= idle_max_speed:
		return 1.0
	var ground := walk_speed
	if not run_clip.is_empty() and speed > _walk_point():
		var t := clampf((speed - _walk_point()) / (_run_point() - _walk_point()), 0.0, 1.0)
		ground = lerpf(walk_speed, run_speed, t)
	return clampf(speed / ground, min_playback_scale, max_playback_scale)


func _walk_point() -> float:
	return walk_full_speed if walk_full_speed > 0.0 else walk_speed


func _run_point() -> float:
	return run_full_speed if run_full_speed > 0.0 else run_speed


## The Action input shown now (Move, Attack, Hit or Death), for tests and the demo.
func current_action() -> StringName:
	if animation_tree == null:
		return &""
	return animation_tree.get(&"parameters/Action/current_state")


## The eased speed the blend uses.
func blend_speed() -> float:
	return _blend_speed


func _on_state_changed(_from: StringName, to: StringName) -> void:
	if to == dead_state:
		_dead = true
		if death_clip.is_empty():
			# No death clip: hold the current pose.
			animation_tree.set(&"parameters/Speed/scale", 0.0)
			_play(MOVE)
		else:
			_play(DEATH)
	elif to == hit_state and not hit_clip.is_empty():
		_play(HIT)
	elif to == attack_state and attack_signal.is_empty() and not attack_clip.is_empty():
		_play(ATTACK)
	else:
		_play(MOVE)


func _play(action: StringName) -> void:
	if action == ATTACK and attack_clip.is_empty():
		return
	animation_tree.set(&"parameters/Action/transition_request", action)


func _build_tree() -> AnimationNodeBlendTree:
	var locomotion := AnimationNodeBlendSpace1D.new()
	locomotion.add_blend_point(_clip(idle_clip), idle_max_speed, -1, &"Idle")
	locomotion.add_blend_point(_clip(walk_clip), _walk_point(), -1, &"Walk")
	var top := _walk_point()
	if not run_clip.is_empty():
		locomotion.add_blend_point(_clip(run_clip), _run_point(), -1, &"Run")
		top = _run_point()
	locomotion.min_space = 0.0
	locomotion.max_space = top * 2.0
	locomotion.value_label = "speed m/s"

	var action := AnimationNodeTransition.new()
	action.xfade_time = blend_time
	# A new hit or bite while one is showing starts it again.
	action.allow_transition_to_self = true
	var inputs: Array[StringName] = [MOVE, ATTACK, HIT, DEATH]
	action.input_count = inputs.size()
	for i in inputs.size():
		action.set("input_%d/name" % i, String(inputs[i]))
		action.set("input_%d/reset" % i, true)

	var root := AnimationNodeBlendTree.new()
	root.add_node(&"Locomotion", locomotion)
	root.add_node(&"Speed", AnimationNodeTimeScale.new())
	root.add_node(&"Action", action)
	root.add_node(&"AttackClip", _attack_node())
	root.add_node(&"HitClip", _clip(hit_clip))
	root.add_node(&"DeathClip", _clip(death_clip))
	root.connect_node(&"Speed", 0, &"Locomotion")
	root.connect_node(&"Action", 0, &"Speed")
	root.connect_node(&"Action", 1, &"AttackClip")
	root.connect_node(&"Action", 2, &"HitClip")
	root.connect_node(&"Action", 3, &"DeathClip")
	root.connect_node(&"output", 0, &"Action")
	return root


func _clip(clip: StringName) -> AnimationNodeAnimation:
	var node := AnimationNodeAnimation.new()
	node.animation = clip
	return node


func _attack_node() -> AnimationNodeAnimation:
	var node := _clip(attack_clip)
	if fit_attack_to_duration and enemy_data != null and enemy_data.attack != null:
		node.use_custom_timeline = true
		node.timeline_length = enemy_data.attack.duration
		node.stretch_time_scale = true
	return node
