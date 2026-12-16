class_name LagEffect
extends Node3D
## The Helper's assist hit (6.2) on an enemy: its AI hangs (stops) for a moment, then lags
## (runs in short stutters) until it recovers. Hybrid of freeze and slow (x, 16 Dec).
## Stops the same AI nodes a takedown stops (TakedownTarget.freeze_nodes) plus the model's
## animation, and keeps its hands off them while a takedown holds them.
## Put it under the enemy root with LagEffect.apply_to(); a second hit restarts it.

## Seconds the AI stands still.
@export var hang_time: float = 1.0
## Seconds of stutter after the hang.
@export var lag_time: float = 2.5
## One stutter: AI off this long, then on this long (half speed on average).
@export var lag_step: float = 0.15
@export var hang_text: String = "[HANG]"
@export var lag_text: String = "[LAG]"

@onready var label: Label3D = $Label3D

var _takedown: TakedownTarget
var _nodes: Array[Node] = []
var _hitboxes: Array[Hitbox] = []
var _saved: Dictionary[Node, ProcessMode] = {}
var _time_left: float = 0.0
var _step_left: float = 0.0
var _running_in_lag: bool = false


## Hits enemy with the effect in scene (restarts it if one is already on). false when the
## enemy cannot take it (no TakedownTarget, or a takedown is on).
static func apply_to(enemy: Node3D, scene: PackedScene) -> bool:
	var takedown := _find_takedown(enemy)
	if takedown == null or _is_busy(takedown):
		return false
	for child in enemy.get_children():
		if child is LagEffect:
			(child as LagEffect).restart()
			return true
	var effect: LagEffect = scene.instantiate()
	effect._takedown = takedown
	enemy.add_child(effect)
	return true


static func _find_takedown(enemy: Node3D) -> TakedownTarget:
	var found := enemy.find_children("*", "TakedownTarget", true, false)
	return found[0] as TakedownTarget if not found.is_empty() else null


## A takedown window or the takedown itself owns the AI nodes now.
static func _is_busy(takedown: TakedownTarget) -> bool:
	return takedown.phase == TakedownTarget.Phase.OPEN or takedown.phase == TakedownTarget.Phase.LOCKED


func _ready() -> void:
	var enemy := get_parent()
	_nodes.assign(_takedown.freeze_nodes)
	if _takedown.visual:
		_nodes.append_array(_takedown.visual.find_children("*", "AnimationMixer", true, false))
	_hitboxes.assign(enemy.find_children("*", "Hitbox", true, false))
	_takedown.executed.connect(_end)
	_takedown.health.died.connect(_end)
	restart()


func restart() -> void:
	_time_left = hang_time + lag_time
	_step_left = lag_step
	_running_in_lag = false
	label.text = hang_text
	_hold(true)


func _physics_process(delta: float) -> void:
	# The takedown holds the nodes: wait, the clock stops too. When its window closes it puts
	# back the modes it found (ours, if we had them stopped); _saved still has the real ones.
	if _is_busy(_takedown):
		return
	_time_left -= delta
	if _time_left <= 0.0:
		_end()
		return
	if _time_left > lag_time:
		return  # still hanging
	label.text = lag_text
	_step_left -= delta
	if _step_left <= 0.0:
		_step_left = lag_step
		_running_in_lag = not _running_in_lag
		_hold(not _running_in_lag)


## Stops (true) or restarts (false) the AI nodes, keeping their own process modes.
func _hold(on: bool) -> void:
	if on:
		for node in _nodes:
			if is_instance_valid(node) and not _saved.has(node):
				_saved[node] = node.process_mode
				node.process_mode = Node.PROCESS_MODE_DISABLED
		for box in _hitboxes:
			if is_instance_valid(box):
				box.set_active(false)  # a stopped bite must not keep hurting
	else:
		for node in _saved:
			if is_instance_valid(node):
				node.process_mode = _saved[node]
		_saved.clear()


## Over, killed, or taken down: the AI runs again at once (death logic must run) and the
## effect goes away.
func _end() -> void:
	if is_queued_for_deletion():
		return
	_hold(false)
	queue_free()
