class_name SlidingBarrier
extends Node
## A wall piece or door panel that slides out of the way, once (7.1): Memory's hidden wall sinks
## into the floor, the quarantine door panel rises. Its body (an AnimatableBody3D) takes the
## collision along, so the way is free when it stops. Then the enemy walk map's door piece
## opens too, through the world_navigation group: no reference is held, and a scene without a
## walk map is fine. It stays open; dying and respawning does not close it (no reload).
## Put it beside the body; the body joins the door_barrier group so bake_navmesh.gd leaves it out.

## The slide began.
signal opening
## The slide ended: the way is free and the walk map door is open.
signal opened

## Group of every barrier body; the walk map bake ignores them (the map has door pieces).
const BARRIER_GROUP := &"door_barrier"
## Group the walk map (world/navigation/world_navigation.gd) joins.
const NAV_GROUP := &"world_navigation"

enum Phase { CLOSED, OPENING, OPEN }

## The moving part: wall piece or door panel, with its CollisionShape3D.
@export var body: AnimatableBody3D
## How far the body moves when opening, in its parent's space: (0, -2.7, 0) sinks a wall
## piece under the floor, (0, 2.6, 0) lifts a door panel.
@export var open_offset: Vector3 = Vector3(0.0, -2.7, 0.0)
## Seconds the slide takes.
@export_range(0.05, 10.0, 0.05) var open_time: float = 1.2
@export var transition: Tween.TransitionType = Tween.TRANS_CUBIC
@export var ease_type: Tween.EaseType = Tween.EASE_IN_OUT
## Door name in the walk map (world/navigation/README.md), e.g. &"MemoryHiddenWall".
## Empty: no walk map door belongs to it.
@export var nav_door: StringName
## Debug: starts open (no slide).
@export var start_open: bool = false

var phase: Phase = Phase.CLOSED
var _closed_position: Vector3


func _ready() -> void:
	body.add_to_group(BARRIER_GROUP)
	_closed_position = body.position
	if start_open:
		phase = Phase.OPENING
		_finish.call_deferred()


func is_open() -> bool:
	return phase == Phase.OPEN


## Starts the slide; does nothing once it began.
func open() -> void:
	if phase != Phase.CLOSED:
		return
	phase = Phase.OPENING
	opening.emit()
	var tween := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_property(body, ^"position", _closed_position + open_offset, open_time) \
			.set_trans(transition).set_ease(ease_type)
	tween.finished.connect(_finish)


func _finish() -> void:
	body.position = _closed_position + open_offset
	phase = Phase.OPEN
	if not nav_door.is_empty():
		get_tree().call_group(NAV_GROUP, &"set_door_open", nav_door, true)
	opened.emit()
