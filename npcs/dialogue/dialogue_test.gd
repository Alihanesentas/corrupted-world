extends Node3D
## Dialogue test scene (6.1): the real player in the hub with two talkers, the HUD and
## the ASCII pass (F2). The Resident's lines change with the repair flags; the Readme
## sign has one branch. debug_spend_integrity / _power / _clock (7, 8, 9) only mark
## Memory / Network / Storage repaired; debug_kill (F4) kills the player (ends a talk).
## The info line shows the flags, the ASCII state and the last dialogue signal.

const REGION_KEYS: Dictionary[StringName, StringName] = {
	&"debug_spend_integrity": &"memory",
	&"debug_spend_power": &"network",
	&"debug_spend_clock": &"storage",
}

@export var player: Player
@export var npcs: Node3D
@export var ascii: Node3D
@export var info: Label
## Where the NPC group stands, from the hub's PlayerStart.
@export var npcs_offset: Vector3 = Vector3(0.0, 0.0, -4.0)

@onready var _world: Node3D = $World

var _last: String = "-"


func _ready() -> void:
	Progression.reset()
	RegionState.reset()
	var start := (_world.get_node(^"Navigation/Hub/Markers/PlayerStart") as Node3D).global_position
	player.global_position = start
	npcs.global_position = start + npcs_offset
	_world.get_node(^"GreyboxPreview/PlayerReference").visible = false
	Events.dialogue_started.connect(func(id: StringName) -> void: _note("dialogue_started(%s)" % id))
	Events.dialogue_finished.connect(func(id: StringName) -> void: _note("dialogue_finished(%s)" % id))
	RegionState.region_flag_set.connect(func(id: StringName) -> void: _note("repaired %s" % id))
	ascii.visibility_changed.connect(_refresh)
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	for action: StringName in REGION_KEYS:
		if event.is_action_pressed(action):
			Events.region_repaired.emit(REGION_KEYS[action])
			return
	if event.is_action_pressed(&"debug_kill"):
		player.health.kill()


func _note(text: String) -> void:
	_last = text
	_refresh()


func _refresh() -> void:
	var flags: PackedStringArray = []
	for id in RegionState.REGIONS:
		flags.append("%s %s" % [id, "OK" if RegionState.is_repaired(id) else "--"])
	info.text = "%s   ascii: %s\nlast: %s\n[E] talk  [7] Memory  [8] Network  [9] Storage  [F2] ascii  [F4] die" % [
		"  ".join(flags), "on" if ascii.visible else "off", _last]
