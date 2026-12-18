class_name SystemEvents
extends Node
## System events (12.16, docs/learning-design.md §4, E2): once the player has repaired
## min_repaired regions, every new repair makes the virus break the oldest repaired region
## that has not had an event yet, up to max_events per run. The event puts an EventConsole
## on that region's terminal (the same screen, now an admin console) and brings Bugs back
## from the region's BugSpawn markers nearest the terminal. Lives in game.tscn.
##
## Why the oldest region: the regions can be repaired in any order, so the player is always
## sent back somewhere they have already been, and each repair makes the run a bit harder.

@export var events: Array[SystemEvent] = []
@export var console_scene: PackedScene
@export var bug_scene: PackedScene
## The world to look for terminals in. Empty: the whole running scene.
@export var world: Node
## Repaired regions needed before the first event.
@export var min_repaired: int = 2
@export var max_events: int = 2
## Seconds between the repair and the event, so the repair's own message is read first.
@export_range(0.0, 10.0, 0.1) var start_delay: float = 3.0

## Regions that have had their event, in the order they started.
var started: Array[StringName] = []
## Bugs the events brought back (tests read it; freed ones stay until the next event).
var bugs: Array[Node3D] = []


func _ready() -> void:
	RegionState.region_flag_set.connect(_on_region_flag_set)


## The event the next repair would start: the oldest repaired region, other than `just`,
## that has an event and has not had it yet. Null when none is due.
func next_event(just: StringName = &"") -> SystemEvent:
	if started.size() >= max_events:
		return null
	var repaired := RegionState.repaired_regions()
	if repaired.size() < min_repaired:
		return null
	for region in repaired:
		if region == just or region in started:
			continue
		var event := _event_for(region)
		if event:
			return event
	return null


## Starts `event` now: the console on the terminal and the Bugs. Null if the region has no
## terminal to put the console on.
func start(event: SystemEvent) -> EventConsole:
	var terminal := _terminal(event.region_id)
	var body := _body_of(terminal)
	if body == null or console_scene == null:
		push_warning("SystemEvents: no terminal for %s" % event.region_id)
		return null
	started.append(event.region_id)
	var console := console_scene.instantiate() as EventConsole
	console.event = event
	add_child(console)
	console.global_transform = body.global_transform
	console.panel.terminal = terminal
	_spawn_bugs(event, body)
	Events.system_event_started.emit(event.region_id, event.title)
	return console


func _on_region_flag_set(region_id: StringName) -> void:
	var event := next_event(region_id)
	if event == null:
		return
	# Booked now, so a second repair inside the delay picks another region.
	started.append(event.region_id)
	if start_delay > 0.0:
		await get_tree().create_timer(start_delay, false).timeout
	started.erase(event.region_id)
	if is_inside_tree():
		start(event)


func _event_for(region: StringName) -> SystemEvent:
	for event in events:
		if event and event.region_id == region:
			return event
	return null


## Bugs at the region's BugSpawn markers nearest the terminal: they guard the console.
func _spawn_bugs(event: SystemEvent, body: Node3D) -> void:
	var markers := _markers_for(event.region_id, body)
	if bug_scene == null or markers == null or event.bug_count <= 0:
		return
	var region := markers.get_parent()
	var spots: Array[Marker3D] = []
	for child in markers.get_children():
		if child is Marker3D and String(child.name).begins_with("BugSpawn"):
			spots.append(child)
	var from := body.global_position
	spots.sort_custom(func(a: Marker3D, b: Marker3D) -> bool:
		return a.global_position.distance_squared_to(from) \
			< b.global_position.distance_squared_to(from))
	for spot in spots.slice(0, event.bug_count):
		var bug := bug_scene.instantiate() as Node3D
		region.add_child(bug)
		bug.global_position = spot.global_position
		bugs.append(bug)


## The region scene's Markers: under the terminal's scene root, else under the node named
## after the region ("Storage": its terminal sits in y's StorageInteractions overlay).
func _markers_for(region: StringName, body: Node3D) -> Node:
	if body.owner and body.owner.has_node(^"Markers"):
		return body.owner.get_node(^"Markers")
	var wanted := String(region).capitalize()
	var found := _find(func(n: Node) -> bool: return n.name == wanted and n.has_node(^"Markers"))
	return found.get_node(^"Markers") if found else null


## The region's RepairTerminal (a plain Node on the terminal's body), or null.
func _terminal(region: StringName) -> RepairTerminal:
	return _find(func(n: Node) -> bool:
		return n is RepairTerminal and (n as RepairTerminal).region_id == region) as RepairTerminal


## First node under the world that passes test, or null.
func _find(test: Callable) -> Node:
	var start_node: Node = world if world else get_tree().current_scene
	if start_node == null:
		start_node = get_tree().root
	var stack: Array[Node] = [start_node]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if test.call(node):
			return node
		stack.append_array(node.get_children())
	return null


static func _body_of(node: Node) -> Node3D:
	while node and not node is Node3D:
		node = node.get_parent()
	return node as Node3D
