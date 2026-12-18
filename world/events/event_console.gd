class_name EventConsole
extends Node3D
## The terminal of a system event (12.16). SystemEvents puts it on a repaired region's
## terminal, whose own [E] is off after the repair, so the player uses the same screen again
## (docs/learning-design.md §4.3, "admin console"). [E] opens the event's shell task on its own
## RepairPanel; `commit` with every goal met ends the event: XP, Events.system_event_finished,
## then the console frees itself once the panel closes.

## The event is fixed (after Events.system_event_finished).
signal finished

@export var event: SystemEvent
## The alert's blink, in seconds per cycle.
@export_range(0.2, 3.0, 0.05) var blink_time: float = 0.9

## Read by ObjectiveTracker, like an expert's.
var region_id: StringName = &""
var is_done: bool = false

@onready var interactable: Interactable = $Fix
@onready var panel: RepairPanel = $RepairPanel
@onready var alert: Label3D = $Alert


func _ready() -> void:
	add_to_group(&"system_event")
	interactable.interacted.connect(_on_interacted)
	panel.committed.connect(_on_committed)
	if event:
		region_id = event.region_id
		alert.text = "! %s" % event.title
	var blink := create_tween().set_loops()
	blink.tween_property(alert, ^"modulate:a", 0.35, blink_time * 0.5)
	blink.tween_property(alert, ^"modulate:a", 1.0, blink_time * 0.5)


func title() -> String:
	return event.title if event else ""


## Opens the event's shell (what [E] does; tests call it directly).
func open_task() -> void:
	if is_done or event == null or event.scenario == null:
		return
	panel.open_shell(event.scenario)


func _on_interacted(_actor: Node3D) -> void:
	open_task()


func _on_committed() -> void:
	if is_done:
		return
	is_done = true
	interactable.enabled = false
	alert.text = "STABLE"
	if event:
		Progression.add_xp(event.xp_reward)
	Events.system_event_finished.emit(region_id)
	finished.emit()
	if panel.is_open():
		await panel.closed
	queue_free()
