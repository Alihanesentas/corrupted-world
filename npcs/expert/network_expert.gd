extends ExpertNPC
## The expert keeps the power turn-in and the data hunt separate from routing rewards.

signal data_goal_changed

enum DataStep { OFF, INTRO, HUNT, RETURN, TERMINAL }
enum GpuStep { OFF, INTRO, FIGHT, CIRCUIT, TERMINAL }

const PowerQuest := preload("res://world/quest/network_power_quest.gd")
const Hunt := preload("res://world/quest/network_trojan_quest.gd")
const Attack := preload("res://world/quest/network_gpu_quest.gd")
@export var data_intro: Dialogue
@export var data_retry: Dialogue
@export var data_hint: Dialogue
@export var data_summary: Dialogue
@export_group("GPU repair")
@export var gpu_intro: Dialogue
@export var gpu_retry: Dialogue
@export var gpu_return: Dialogue
@export var gpu_hint: Dialogue
@export var gpu_summary: Dialogue
@export var gpu_circuit: CircuitPuzzle
var gpu_step: GpuStep = GpuStep.OFF
var attack := Attack.new()
var _talk_gpu_step: GpuStep = GpuStep.OFF
var data_step: DataStep = DataStep.OFF
var hunt := Hunt.new()
var _room: Node3D
var _talk_step: DataStep = DataStep.OFF
var _routing_summary: Dialogue


func _ready() -> void:
	super()
	_routing_summary = summary
	summary = _one_line("For power, type 'ping gateway' at the computer upstairs and press Enter.")
	var markers := _region_markers()
	if markers:
		_room = markers.get_parent() as Node3D
		var repair := _room.get_node(^"Interactions/NetworkPC/Repair")
		repair.connect(&"cable_connected", _on_cable_connected)
	hunt.changed.connect(_on_hunt_changed)
	add_child(attack)
	attack.changed.connect(_on_attack_changed)
	panel.committed.connect(_on_gpu_verified)


func start_quest() -> void:
	if quest != null or phase != Phase.INTRO:
		return
	var markers := _region_markers()
	if markers == null:
		return
	var task := PowerQuest.new()
	quest = task
	quest.finished.connect(_on_quest_finished)
	task.place(markers, shard_lines)
	_set_phase(Phase.QUEST)
	talker.dialogue = retry
	Events.shard_collected.emit(region_id, 0, quest.total, "")


func _on_quest_finished() -> void:
	_set_phase(Phase.EXERCISE)
	talker.dialogue = hint


func _on_talk_started() -> void:
	_talk_step = data_step
	_talk_gpu_step = gpu_step
	super()


func _on_talk_finished() -> void:
	if _player is Player and (_player as Player).health.is_dead():
		_play(idle_clip)
		return
	if phase != Phase.EXERCISE and data_step == DataStep.OFF and gpu_step == GpuStep.OFF:
		super()
		return
	_play(idle_clip)
	if not is_instance_valid(_player) or _flat_distance(_player) > talker.leave_radius:
		return
	# A last kill during a reminder still requires hearing the answer.
	if _talk_step != data_step or _talk_gpu_step != gpu_step:
		return
	if phase == Phase.EXERCISE:
		is_done = true
		_set_phase(Phase.DONE)
		Events.expert_finished.emit(region_id)
	elif data_step == DataStep.INTRO:
		if quest is PowerQuest:
			(quest as PowerQuest).remove_guards()
		_set_data_step(DataStep.HUNT, data_retry)
		hunt.start(_room)
	elif data_step == DataStep.RETURN:
		_set_data_step(DataStep.TERMINAL, data_summary)
	elif gpu_step == GpuStep.INTRO:
		_set_gpu_step(GpuStep.FIGHT, gpu_retry)
		attack.start(_room)
	elif gpu_step == GpuStep.CIRCUIT:
		panel.open_circuit.call_deferred([gpu_circuit] as Array[CircuitPuzzle])
	elif gpu_step == GpuStep.TERMINAL:
		talker.dialogue = gpu_summary


func restore(done: bool, saved_phase: int) -> void:
	super(done, saved_phase)
	if phase == Phase.EXERCISE:
		talker.dialogue = hint


func _on_cable_connected(index: int) -> void:
	if index == 0:
		_set_data_step(DataStep.INTRO, data_intro)
	elif index == 1:
		summary = _routing_summary
		data_step = DataStep.OFF
		_set_gpu_step(GpuStep.INTRO, gpu_intro)
	elif index == 2:
		_set_gpu_step(GpuStep.OFF, summary)


func _set_gpu_step(next: GpuStep, dialogue: Dialogue) -> void:
	gpu_step = next
	mark.visible = next in [GpuStep.INTRO, GpuStep.CIRCUIT]
	talker.dialogue = dialogue
	data_goal_changed.emit()


func _on_attack_changed() -> void:
	if attack.remaining == 0:
		_set_gpu_step(GpuStep.CIRCUIT, gpu_return)
	else:
		data_goal_changed.emit()


func _on_gpu_verified() -> void:
	if gpu_step != GpuStep.CIRCUIT or not panel.is_circuit_open():
		return
	_set_gpu_step(GpuStep.TERMINAL, gpu_summary)
	# Both cards survive a reload even though individual cables do not.
	var paid := ClueBook.has(command_card) and ClueBook.has(target_card)
	_give_card(command_card, command_text)
	_give_card(target_card, target_text)
	if not paid:
		Progression.add_xp(xp_reward)
	await panel.closed
	if is_instance_valid(_player):
		talker.dialogue = gpu_hint
		talker.start(_player)


func _on_hunt_changed() -> void:
	if hunt.count == Hunt.TRAPS.size():
		_set_data_step(DataStep.RETURN, data_hint)
	else:
		data_goal_changed.emit()


func _set_data_step(next: DataStep, dialogue: Dialogue) -> void:
	data_step = next
	mark.visible = next in [DataStep.INTRO, DataStep.RETURN]
	talker.dialogue = dialogue
	data_goal_changed.emit()


func data_objective() -> Dictionary:
	match data_step:
		DataStep.INTRO:
			return {"id": &"network_expert", "text": "Talk to the NETWORK expert", "target": self}
		DataStep.HUNT:
			return {"id": &"network_trojans", "text": "Eliminate Trojans (%d/%d)" % [hunt.count, Hunt.TRAPS.size()],
				"target": null}
		DataStep.RETURN:
			return {"id": &"network_expert", "text": "Return to the NETWORK expert", "target": self}
		DataStep.TERMINAL:
			return {"id": &"network_data", "text": "Restore the data connection",
				"target": _room.get_node(^"Interactions/NetworkPC/Points/Data")}
	match gpu_step:
		GpuStep.INTRO:
			return {"id": &"network_expert", "text": "Talk to the NETWORK expert", "target": self}
		GpuStep.FIGHT:
			return {"id": &"network_gpu_wave", "target": null,
				"text": "Eliminate remaining enemies (%d/%d)" % [attack.remaining, Attack.TOTAL]}
		GpuStep.CIRCUIT:
			return {"id": &"network_expert", "text": "Return to the NETWORK expert", "target": self}
		GpuStep.TERMINAL:
			return {"id": &"network_gpu", "text": "Reconnect the GPU cable",
				"target": _room.get_node(^"Interactions/NetworkPC/Points/GPU")}
	return {}
