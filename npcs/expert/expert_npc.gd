class_name ExpertNPC
extends StaticBody3D
## A region's expert (12.20, decided 18 Dec 2026, x: U1a, U2a). Stands on its spot, turns to the
## player within face_radius and shows "!" until its exercise is done. [E] Talk opens a short
## conversation (6.1 DialogueTalker); when it ends with the player still close, the circuit panel
## opens with the expert's puzzles. Solving them gives XP, sends Events.expert_finished (the
## ObjectiveTracker moves on to the region's repair) and the expert tells a hint for the
## region's repair. Later talks repeat a short summary.
##
## Phases: INTRO (first talk, then the panel), EXERCISE (panel closed unsolved: a short retry
## line, then the panel again), DONE (summary only). The ObjectiveTracker finds it through the
## "expert" group and reads region_id and is_done.

enum Phase { INTRO, EXERCISE, DONE }

## The region this expert teaches for (memory, network, storage).
@export var region_id: StringName = &"memory"
## Shown above its head.
@export var display_name: String = "MEMORY EXPERT"
## First conversation; the panel opens when it ends.
@export var intro: Dialogue
## Said when the player comes back before solving; the panel opens again after it.
@export var retry: Dialogue
## Said right after the exercise is solved: the hint for the region's repair.
@export var hint: Dialogue
## Every later talk.
@export var summary: Dialogue
## The exercise on the circuit panel, solved one after another.
@export var puzzles: Array[CircuitPuzzle] = []
## XP for solving the exercise (an enemy gives about 10).
@export var xp_reward: int = 50
## It turns to the player closer than this (flat metres).
@export var face_radius: float = 8.0
@export var turn_speed: float = 5.0
@export var idle_clip: StringName = &"Idle"
@export var talk_clip: StringName = &"Idle_Talking"

var phase: Phase = Phase.INTRO
## Read by the ObjectiveTracker: true once the exercise is solved.
var is_done: bool = false

@onready var talk: Interactable = $Talk
@onready var talker: DialogueTalker = $Talker
@onready var panel: RepairPanel = $RepairPanel
@onready var mark: Label3D = $Mark
@onready var name_label: Label3D = $NameLabel

var _player: Node3D
var _animations: AnimationPlayer


func _ready() -> void:
	add_to_group(&"expert")
	_animations = $ExpertModel.find_child("AnimationPlayer", true, false) as AnimationPlayer
	name_label.text = display_name
	talker.talk_started.connect(_on_talk_started)
	talker.talk_finished.connect(_on_talk_finished)
	panel.committed.connect(_on_solved)
	_set_phase(Phase.INTRO)
	_play(idle_clip)


func _physics_process(delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group(&"player") as Node3D
		return
	var to := _player.global_position - global_position
	if Vector2(to.x, to.z).length() > face_radius:
		return
	rotation.y = lerp_angle(rotation.y, atan2(to.x, to.z), clampf(turn_speed * delta, 0.0, 1.0))


## Opens the exercise on the circuit panel (after a talk, or from tests).
func open_exercise() -> void:
	if phase == Phase.DONE or puzzles.is_empty():
		return
	_set_phase(Phase.EXERCISE)
	panel.open_circuit(puzzles)


func _set_phase(next: Phase) -> void:
	phase = next
	match phase:
		Phase.INTRO:
			talker.dialogue = intro
		Phase.EXERCISE:
			talker.dialogue = retry if retry else intro
		Phase.DONE:
			talker.dialogue = summary if summary else hint
	mark.visible = phase != Phase.DONE


func _on_talk_started() -> void:
	_play(talk_clip)


func _on_talk_finished() -> void:
	_play(idle_clip)
	if phase == Phase.DONE:
		talker.dialogue = summary if summary else hint
		return
	# Walked away mid-talk: no panel; the next talk starts again.
	if _player == null or _flat_distance(_player) > talker.leave_radius:
		return
	open_exercise.call_deferred()


func _on_solved() -> void:
	if is_done:
		return
	is_done = true
	_set_phase(Phase.DONE)
	Progression.add_xp(xp_reward)
	Events.expert_finished.emit(region_id)
	# The panel closes a moment after "CIRCUIT VERIFIED"; then the hint.
	await panel.closed
	if hint and _player:
		talker.dialogue = hint
		talker.start(_player)


func _flat_distance(body: Node3D) -> float:
	var to := body.global_position - talk.global_position
	return Vector2(to.x, to.z).length()


func _play(clip: StringName) -> void:
	if _animations and _animations.has_animation(clip) and _animations.current_animation != clip:
		_animations.play(clip, 0.25)
