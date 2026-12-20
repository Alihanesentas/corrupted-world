extends AccessNotice
## Gate the three maintenance tasks on the same screen, separate from the final shell.

signal verified

const TASK := preload("res://world/terminal/scenarios/network_power.tres")
const DATA := preload("res://world/terminal/scenarios/network_data.tres")
const GPU := preload("res://world/terminal/scenarios/network_gpu.tres")
const NetworkExpert := preload("res://npcs/expert/network_expert.gd")
const PowerShell := preload("res://world/interactables/network_pc_case/power_shell.gd")
@onready var panel: RepairPanel = $"../RepairPanel"


func request(index: int) -> void:
	if panel.is_open() or get_tree().paused:
		return
	var expert := _network_expert()
	if not expert or expert.phase == ExpertNPC.Phase.INTRO:
		show_text("ACCESS DENIED\nTalk to the Network Expert first.")
		return
	if index == 2:
		match expert.gpu_step:
			NetworkExpert.GpuStep.FIGHT:
				show_text("GPU UNDER ATTACK\nEnemies remaining: %d" % expert.attack.remaining)
			NetworkExpert.GpuStep.CIRCUIT:
				show_text("THREATS ELIMINATED\nReturn to the Network Expert.")
			NetworkExpert.GpuStep.TERMINAL:
				_open(GPU, "cat /var/log/gpu.log")
			_:
				show_text("ACCESS DENIED\nTalk to the Network Expert first.")
		return
	if index == 1:
		match expert.data_step:
			NetworkExpert.DataStep.HUNT:
				show_text("DATA CONNECTION BLOCKED\nEliminate Trojans (%d/4)" % expert.hunt.count)
			NetworkExpert.DataStep.RETURN:
				show_text("THREATS ELIMINATED\nReturn to the Network Expert.")
			NetworkExpert.DataStep.TERMINAL:
				_open(DATA, "ip route")
			_:
				show_text("ACCESS DENIED\nTalk to the Network Expert first.")
		return
	if not expert.is_done:
		if expert.quest and not expert.quest.is_done():
			var missing := PackedStringArray()
			for part in expert.quest.shards:
				if is_instance_valid(part) and not part.is_queued_for_deletion():
					missing.append(String(part.get_parent().name).capitalize())
			show_text("ACCESS DENIED (%d/%d)\nMissing <#> parts: %s" % [
				expert.quest.count, expert.quest.total, ", ".join(missing)])
		else:
			show_text("ACCESS DENIED\nReturn the three parts to the Network Expert.")
		return
	_open(TASK, "ping gateway")


func _open(task: TerminalScenario, answer: String) -> void:
	hide_now()
	panel.open_shell(task)
	if not panel.is_shell_open():
		return
	var screen := panel.get_node(^"%Shell") as ShellScreen
	# ShellScreen keeps its interpreter when reopening the same scenario.
	if not screen.shell is PowerShell:
		var diagnostic := PowerShell.new(task, answer)
		diagnostic.exited.connect(panel.close)
		diagnostic.verified.connect(_on_verified)
		screen.shell = diagnostic


func _on_verified() -> void:
	panel.close()
	verified.emit()


func _network_expert() -> NetworkExpert:
	for npc in get_tree().get_nodes_in_group(&"expert"):
		if npc is NetworkExpert and npc.region_id == &"network":
			return npc
	return null
