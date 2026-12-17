class_name ArenaGate
extends AnimatableBody3D
## The Core arena's entry gate (9.4, decision 7): it rises out of the floor when the Virus fight
## starts, and sinks back when the boss dies or the player dies (the fight resets). Unlike
## SlidingBarrier it moves both ways, many times. The body carries its collision along, so the
## way is shut while it is up. It joins the door_barrier group so the walk map bake leaves it
## out (the boss never needs to path out of the arena).

## The gate finished rising: the way is shut.
signal closed
## The gate finished sinking: the way is free.
signal opened

## Where the gate rests when open, relative to its closed position in the parent's space.
## (0, -4.4, 0) hides a 4 m gate under the floor.
@export var open_offset: Vector3 = Vector3(0.0, -4.4, 0.0)
## Seconds a rise or a sink takes.
@export_range(0.05, 5.0, 0.05) var move_time: float = 0.6
## Debug: start shut.
@export var start_closed: bool = false

var _closed_position: Vector3
var _closed: bool = false
var _tween: Tween


func _enter_tree() -> void:
	add_to_group(&"door_barrier")


func _ready() -> void:
	# The scene places the gate where it stands when shut.
	_closed_position = position
	_closed = start_closed
	if not start_closed:
		position = _closed_position + open_offset


func is_closed() -> bool:
	return _closed


func close() -> void:
	if _closed:
		return
	_closed = true
	_slide(_closed_position, closed)


func open() -> void:
	if not _closed:
		return
	_closed = false
	_slide(_closed_position + open_offset, opened)


func _slide(to: Vector3, done: Signal) -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, ^"position", to, move_time)
	_tween.tween_callback(done.emit)
