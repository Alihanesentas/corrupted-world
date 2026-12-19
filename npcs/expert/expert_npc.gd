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
##
## Region task (x 19 Dec 2026, decisions 1a, 2a, 3a): with shard_lines set, the first talk
## sends the player for three data shards instead (QUEST). Bringing them in gives the command
## clue card; the circuit exercise then gives the target clue card, so the terminal's `hint`
## opens piece by piece (ClueBook).

enum Phase { INTRO, QUEST, EXERCISE, DONE }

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

@export_group("Region task")
## One log fragment per data shard (empty: no task, the panel opens after the intro).
@export var shard_lines: PackedStringArray = []
## Said while the shards are still out.
@export_multiline var quest_line: String = ""
## Said when the last shard is in, before the panel opens.
@export_multiline var quest_done_line: String = ""
## Clue cards: the command (from the shards) and the flag or target (from the exercise).
@export var command_card: StringName = &""
@export var command_text: String = ""
@export var target_card: StringName = &""
@export var target_text: String = ""
## Guards each shard.
@export var bug_scene: PackedScene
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
## The region task, once started.
var quest: ShardQuest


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


## Sends the player for the shards (after the first talk, or from tests).
func start_quest() -> void:
	if quest != null or shard_lines.is_empty():
		return
	quest = ShardQuest.new()
	quest.finished.connect(_on_quest_finished)
	quest.start(region_id, shard_lines, self, _region_markers(), bug_scene)
	_set_phase(Phase.QUEST)
	Events.shard_collected.emit(region_id, 0, quest.total, "")  # the objective moves to a shard


## The objective's target while the shards are out: the nearest one left, else null.
func quest_target() -> Node3D:
	if phase != Phase.QUEST or quest == null:
		return null
	var from := _player.global_position if _player else global_position
	return quest.next_shard(from)


func _on_quest_finished() -> void:
	_give_card(command_card, command_text)
	_set_phase(Phase.EXERCISE)
	talker.dialogue = _one_line(quest_done_line) if quest_done_line != "" else talker.dialogue


func _give_card(card: StringName, text: String) -> void:
	if card != &"" and ClueBook.add(card):
		Events.clue_found.emit(card, text)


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
		Phase.QUEST:
			talker.dialogue = _one_line(quest_line) if quest_line != "" else intro
		Phase.EXERCISE:
			talker.dialogue = retry if retry else intro
		Phase.DONE:
			talker.dialogue = summary if summary else hint
	mark.visible = phase != Phase.DONE and phase != Phase.QUEST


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
	if phase == Phase.QUEST:
		return
	if phase == Phase.INTRO and not shard_lines.is_empty():
		start_quest()
		return
	open_exercise.call_deferred()


func _on_solved() -> void:
	if is_done:
		return
	is_done = true
	_give_card(target_card, target_text)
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


## Back to a saved state (SaveController): done skips to the summary; otherwise the phase it
## had (a quest in progress starts over, since shards are not saved).
func restore(done: bool, saved_phase: int) -> void:
	if done:
		is_done = true
		_set_phase(Phase.DONE)
	elif saved_phase == Phase.EXERCISE:
		_set_phase(Phase.EXERCISE)


## A one-line Dialogue in this expert's voice (quest reminders, made in code).
func _one_line(text: String) -> Dialogue:
	var line := DialogueLine.new()
	line.text = text
	var branch := DialogueBranch.new()
	branch.lines = [line] as Array[DialogueLine]
	var d := Dialogue.new()
	d.npc_id = intro.npc_id if intro else &""
	d.speaker = intro.speaker if intro else display_name
	d.branches = [branch] as Array[DialogueBranch]
	return d


## The region scene's Markers (BugSpawn spots for the shards), or null.
func _region_markers() -> Node:
	var wanted := String(region_id).capitalize()
	var stack: Array[Node] = [get_tree().current_scene if get_tree().current_scene
		else get_tree().root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node.name == wanted and node.has_node(^"Markers"):
			return node.get_node(^"Markers")
		stack.append_array(node.get_children())
	return null
