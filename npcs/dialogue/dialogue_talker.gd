class_name DialogueTalker
extends Node
## Makes an NPC talk (6.1). Put it next to the NPC's Interactable ("[E] Talk", 6.5):
## using the Interactable picks the lines (Dialogue.pick_lines, from the run's state)
## and opens a DialoguePanel. The player can keep moving; the conversation ends on its
## last line, when the player walks past leave_radius, or when the player dies.
## Tells the rest of the game with Events.dialogue_started / dialogue_finished
## (once each per conversation). Only one conversation runs at a time.

## Sent after Events.dialogue_started / dialogue_finished, for the NPC's own scene.
signal talk_started
signal talk_finished

@export var dialogue: Dialogue
## Empty = the sibling named "Interactable".
@export var interactable: Interactable
## Made the first time this NPC talks, as a child of this node.
@export var panel_scene: PackedScene = preload("res://npcs/dialogue/dialogue_panel.tscn")
## Horizontal metres from the Interactable; walking past it ends the talk.
@export var leave_radius: float = 6.0
## Seconds between distance checks while talking.
@export var check_interval: float = 0.25

## The talker whose conversation is open, or null.
static var _active: DialogueTalker = null

var _panel: DialoguePanel
var _timer: Timer
var _actor: Node3D


func _ready() -> void:
	if interactable == null:
		interactable = get_parent().get_node_or_null(^"Interactable") as Interactable
	if interactable != null:
		interactable.interacted.connect(start)
	_timer = Timer.new()
	_timer.wait_time = check_interval
	_timer.timeout.connect(_check_distance)
	add_child(_timer)
	Events.player_died.connect(stop)


## Starts the conversation with `actor` (the player). false = another one is open,
## there is no dialogue, or no branch has lines now.
func start(actor: Node3D) -> bool:
	if _active != null or dialogue == null:
		return false
	var lines := dialogue.pick_lines()
	if lines.is_empty():
		return false
	if _panel == null:
		_panel = panel_scene.instantiate() as DialoguePanel
		add_child(_panel)
		_panel.closed.connect(_on_panel_closed)
	_active = self
	_actor = actor
	if interactable != null:
		interactable.enabled = false  # hides "[E] Talk" while talking
	_timer.start()
	Events.dialogue_started.emit(dialogue.npc_id)
	talk_started.emit()
	_panel.open(dialogue, lines)
	return true


## Ends the conversation now (no-op when this NPC is not talking).
func stop() -> void:
	if is_talking():
		_panel.close()  # → _on_panel_closed


func is_talking() -> bool:
	return _active == self


func get_panel() -> DialoguePanel:
	return _panel


## Static, so tests can see whether any conversation is open.
static func active() -> DialogueTalker:
	return _active


## The NPC left the tree mid-talk: the panel goes with it, so finish here.
func _exit_tree() -> void:
	if is_talking():
		_active = null
		Events.dialogue_finished.emit(dialogue.npc_id)


func _on_panel_closed() -> void:
	if not is_talking():
		return
	_active = null
	_actor = null
	_timer.stop()
	if interactable != null:
		interactable.enabled = true
	Events.dialogue_finished.emit(dialogue.npc_id)
	talk_finished.emit()


func _check_distance() -> void:
	if not is_instance_valid(_actor) or interactable == null:
		stop()
		return
	var offset := _actor.global_position - interactable.global_position
	offset.y = 0.0
	if offset.length() > leave_radius:
		stop()
