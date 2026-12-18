class_name HoldInteract
extends Node
## Hold-to-use for an Interactable (7.1, the dead link routers): pressing interact starts a fill
## instead of acting; the key must stay down for hold_time, then `completed` goes out. Letting go
## early, walking out of reach, a takedown taking the focus or the Interactable turning off
## cancels it: nothing happens and the fill drains back in release_time. hold_time 0 = instant.
## No HUD: the owner shows the fill on the object itself (progress_changed).
## Put it beside the Interactable and act on `completed` instead of `interacted`.

## The key went down and a fill began (not sent with hold_time 0).
signal started
## Fill from 0 to 1, every frame it changes.
signal progress_changed(ratio: float)
## The key was held for hold_time (or pressed, with hold_time 0).
signal completed
## Let go (or lost the focus) before the fill was full.
signal cancelled

@export var interactable: Interactable
## Off: presses are ignored (no fill, no completed), e.g. a router that is already lit.
@export var enabled: bool = true
## Seconds the key must stay down. 0: acts on the press, like a plain Interactable.
@export_range(0.0, 10.0, 0.1) var hold_time: float = 3.0
## Seconds an unfinished fill takes to drain back to 0.
@export_range(0.0, 2.0, 0.05) var release_time: float = 0.3

var ratio: float = 0.0
var _holding: bool = false


func _ready() -> void:
	interactable.interacted.connect(_on_interacted)
	interactable.focus_changed.connect(_on_focus_changed)
	set_process(false)


func is_holding() -> bool:
	return _holding


func _on_interacted(_actor: Node3D) -> void:
	if not enabled or _holding:
		return
	if hold_time <= 0.0:
		completed.emit()
		return
	_holding = true
	set_process(true)
	started.emit()


func _on_focus_changed(focused: bool) -> void:
	if not focused:
		_cancel()


func _process(delta: float) -> void:
	if _holding and not (Input.is_action_pressed(&"interact") and interactable.enabled):
		_cancel()
	if _holding:
		_set_ratio(ratio + delta / hold_time)
		if ratio >= 1.0:
			_holding = false
			set_process(false)
			# The next hold starts empty; the owner already shows the result.
			ratio = 0.0
			completed.emit()
		return
	# Draining after a cancel.
	_set_ratio(ratio - delta / release_time if release_time > 0.0 else 0.0)
	if ratio <= 0.0:
		set_process(false)


## Stops a running fill from outside (pause, death): same as letting go early.
func cancel() -> void:
	_cancel()


func _cancel() -> void:
	if not _holding:
		return
	_holding = false
	cancelled.emit()


func _set_ratio(value: float) -> void:
	value = clampf(value, 0.0, 1.0)
	if value != ratio:
		ratio = value
		progress_changed.emit(ratio)
