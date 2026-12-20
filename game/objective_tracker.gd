class_name ObjectiveTracker
extends Node
## The player's current goal (6.3, x 17 Dec 2026): the regions in a fixed order, Memory →
## Network → Storage, then the Core, then the Virus. Listens to region repairs and the Core
## fight and sends Events.objective_changed with the goal's text and the node to point at.
## Never polls: the goal only moves on a signal. Lives in game.tscn next to the world.
##
## Where a goal is: a GuideWaypoint with the region's id, else the body of that region's
## RepairTerminal; the Core goal points at the BossArena, the fight at the boss. The Helper
## leads the player to whatever the current goal points at (12.19).
##
## Experts (12.19, decided 18 Dec 2026, x: H2a): a region with an unfinished expert (a node in
## the "expert" group with that region_id and is_done false) sends the player to the expert
## first, goal id "<region>_expert"; Events.expert_finished moves the goal on to the repair.
##
## Core gate (12.3): with every region repaired, the Core goal first sends the player to wire
## the gate's circuit, goal id "core_gate"; its `wired` signal moves the goal on.
##
## System events (12.16): an open event (an EventConsole, group "system_event") comes before
## every goal but the boss fight, goal id "<region>_event". Finishing it moves the goal back.

## Regions in the order the player is sent to them (x's decision: fixed order).
@export var region_order: Array[StringName] = [&"memory", &"network", &"storage"]
## The world to look for goal nodes in. Empty: the whole running scene.
@export var world: Node
## Goal text per region; %s is the region's name in capitals.
@export var repair_text: String = "Repair %s"
## Goal text while a region's expert is still waiting; %s is the region's name in capitals.
@export var expert_text: String = "Talk to the %s expert"
## Goal text while an expert's data shards are out: found, total, region.
@export var shard_text: String = "Collect data shards (%d/%d) for the %s expert"
## Goal text for an open system event: the event's title, then the region in capitals.
@export var event_text: String = "Fix the %s at the %s terminal"
## Core goal while the Core gate's circuit is not wired yet (12.3).
@export var gate_text: String = "Wire the CORE gate"
@export var core_text: String = "Enter the CORE"
@export var boss_text: String = "Defeat the VIRUS"

## Current goal id: a region id, &"core", &"virus", or &"" when the game is won.
var current_id: StringName = &""
var current_text: String = ""
var current_target: Node3D = null

var _arena: BossArena = null
var _fighting: bool = false
var _won: bool = false
var _network_expert: Node


func _ready() -> void:
	add_to_group(&"objective_tracker")
	Events.region_repaired.connect(_on_region_repaired)
	Events.boss_defeated.connect(_on_boss_defeated)
	Events.expert_finished.connect(_on_expert_finished)
	Events.shard_collected.connect(func(_r: StringName, _c: int, _t: int, _l: String) -> void:
		refresh.call_deferred())
	Events.system_event_started.connect(_on_system_event)
	Events.system_event_finished.connect(_on_system_event)
	# Deferred: the world's nodes (terminals, arena) must be in the tree first.
	_start.call_deferred()


func _start() -> void:
	for expert in get_tree().get_nodes_in_group(&"expert"):
		if expert.get(&"region_id") == &"network" and expert.has_signal(&"data_goal_changed"):
			_network_expert = expert
			expert.connect(&"data_goal_changed", refresh)
			break
	_arena = _find_first(func(n: Node) -> bool: return n is BossArena) as BossArena
	if _arena:
		_arena.fight_started.connect(_on_fight_started)
		_arena.fight_reset.connect(_on_fight_reset)
	for gate in get_tree().get_nodes_in_group(&"core_gate"):
		if gate.has_signal(&"wired"):
			gate.wired.connect(refresh)
	refresh()


## Works out the goal again and sends it if it changed (tests call it after a reset).
func refresh() -> void:
	var id := _next_goal()
	var text := ""
	var target: Node3D = null
	var event := _open_event() if id != &"" and id != &"virus" else null
	var data_goal: Dictionary = {}
	if id == &"network" and is_instance_valid(_network_expert):
		data_goal = _network_expert.call(&"data_objective")
	if event:
		id = StringName(String(event.region_id) + "_event")
		text = event_text % [event.title(), String(event.region_id).to_upper()]
		target = event
	elif not data_goal.is_empty():
		id = data_goal.id
		text = data_goal.text
		target = data_goal.target
	else:
		match id:
			&"":
				pass
			&"core":
				var gate := _unwired_gate()
				if gate:
					id = &"core_gate"
					text = gate_text
					target = gate
				else:
					text = core_text
					target = _arena
			&"virus":
				text = boss_text
				target = _arena.boss if _arena else null
			_:
				var expert := _region_expert(id)
				var shard: Node3D = expert.call(&"quest_target") \
					if expert and expert.has_method(&"quest_target") else null
				if shard:
					var q: ShardQuest = expert.get(&"quest")
					text = shard_text % [q.count, q.total, String(id).to_upper()]
					target = shard
					id = StringName(String(id) + "_shards")
				elif expert:
					text = expert_text % String(id).to_upper()
					target = expert
					id = StringName(String(id) + "_expert")
				else:
					text = repair_text % String(id).to_upper()
					target = _region_target(id)
	if id == current_id and text == current_text and target == current_target:
		return
	current_id = id
	current_text = text
	current_target = target
	Events.objective_changed.emit(id, text, target)


func _next_goal() -> StringName:
	if _won:
		return &""
	for region in region_order:
		if not RegionState.is_repaired(region):
			return region
	return &"virus" if _fighting else &"core"


func _region_target(region: StringName) -> Node3D:
	var waypoint := _find_first(func(n: Node) -> bool:
		return n is GuideWaypoint and (n as GuideWaypoint).region_id == region)
	if waypoint:
		return waypoint as Node3D
	var terminal := _find_first(func(n: Node) -> bool:
		return n is RepairTerminal and (n as RepairTerminal).region_id == region)
	# RepairTerminal is a plain Node on the terminal's body: point at the nearest 3D parent.
	while terminal and not terminal is Node3D:
		terminal = terminal.get_parent()
	return terminal as Node3D


## The region's expert the player has not finished with yet, or null. Found by group, not under
## world: experts stand in game.tscn next to the world (12.20).
func _region_expert(region: StringName) -> Node3D:
	for node in get_tree().get_nodes_in_group(&"expert"):
		if node is Node3D and node.get(&"region_id") == region and not node.get(&"is_done"):
			return node as Node3D
	return null


## The Core gate (12.3) while its circuit still needs wiring, or null.
func _unwired_gate() -> Node3D:
	for node in get_tree().get_nodes_in_group(&"core_gate"):
		if node is Node3D and not node.get(&"is_wired"):
			return node as Node3D
	return null


## The oldest system event still open, or null.
func _open_event() -> EventConsole:
	for node in get_tree().get_nodes_in_group(&"system_event"):
		if node is EventConsole and not (node as EventConsole).is_done:
			return node
	return null


## First node under the world (depth first) that passes test, or null.
func _find_first(test: Callable) -> Node:
	var start: Node = world if world else get_tree().current_scene
	if start == null:
		start = get_tree().root
	var stack: Array[Node] = [start]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if test.call(node):
			return node
		var children := node.get_children()
		for i in range(children.size() - 1, -1, -1):
			stack.append(children[i])
	return null


func _on_region_repaired(_region_id: StringName) -> void:
	# RegionState hears the same signal; wait a frame so its flag is set first.
	refresh.call_deferred()


func _on_expert_finished(_region_id: StringName) -> void:
	refresh.call_deferred()


func _on_fight_started() -> void:
	_fighting = true
	refresh()


func _on_fight_reset() -> void:
	_fighting = false
	refresh()


func _on_boss_defeated() -> void:
	_won = true
	_fighting = false
	refresh()


func _on_system_event(_region_id: StringName, _title: String = "") -> void:
	refresh.call_deferred()
