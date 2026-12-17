class_name RouterSequence
extends Node
## The dead link room's puzzle (7.1): the routers must be linked in `order`. A right press
## lights that router; a wrong one puts every router dark and the sequence starts again (no
## wait, no penalty). When the last one lights, the link is restored: every router stays lit
## and silent, the barriers open and link_restored goes out (7.2 reward, 7.7 quest listen).
## It lives in the room's scene: dying and respawning do not touch it.

## Linked routers so far, out of total.
signal progress_changed(step: int, total: int)
## A wrong router was pressed; everything went dark.
signal failed
## Every router linked in order.
signal link_restored

@export var routers: Array[LinkRouter] = []
## Symbols in the order they must be linked.
@export var order: Array[StringName] = [&">", &"<", &"="]
## Opened when the link is restored, in this scene.
@export var barriers: Array[SlidingBarrier] = []
## Every SlidingBarrier in this group opens too: the room's exit door and the wall piece on
## Network's side live in different region scenes, which cannot point at each other.
@export var barrier_group: StringName = &"dead_link_exit"

@export_group("Debug")
## Starts restored: routers lit, barriers open.
@export var start_done: bool = false

var step: int = 0
var _done: bool = false


func _ready() -> void:
	for router in routers:
		router.pressed.connect(_on_router_pressed)
	if start_done:
		_restore.call_deferred()


func is_restored() -> bool:
	return _done


func _on_router_pressed(router: LinkRouter) -> void:
	if _done or router.is_lit():
		return
	if router.symbol == order[step]:
		router.light_up()
		step += 1
		progress_changed.emit(step, order.size())
		if step == order.size():
			_restore()
		return
	for other in routers:
		other.go_dark()
	step = 0
	failed.emit()
	progress_changed.emit(step, order.size())


func _restore() -> void:
	if _done:
		return
	_done = true
	step = order.size()
	for router in routers:
		router.light_up()
		router.set_usable(false)
	for barrier in barriers:
		barrier.open()
	if not barrier_group.is_empty():
		get_tree().call_group(barrier_group, &"open")
	link_restored.emit()
