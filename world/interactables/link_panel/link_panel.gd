class_name LinkPanel
extends CanvasLayer
## The dead link router's panel (7.1): a cable and a port in the middle of the screen while the
## link key is held. Opens on the hold's start and the plug follows the fill; on a cancel the
## plug slides back and the panel closes. A finished hold seats the plug with a click, says
## CONNECTED for complete_time seconds and closes. Death and leaving PLAYING (Esc) close it at
## once. The game keeps running behind it; the music is not touched.
## Put it beside the router's HoldInteract.

signal opened
signal closed

@export var hold: HoldInteract
## Seconds CONNECTED stays up before the panel closes (the router waits as long).
@export_range(0.0, 5.0, 0.1) var complete_time: float = 1.0
## Seconds the plug takes to slide all the way back after a cancel.
@export_range(0.0, 1.0, 0.05) var retract_time: float = 0.25
@export var linking_text: String = "LINKING..."
@export var connected_text: String = "CONNECTED"
## Bar colour at the start of the fill and when it is full (like the router's floor light).
@export var fill_start: Color = Color(0.92, 0.95, 0.92)
@export var fill_end: Color = Color(1.0, 0.72, 0.3)

@onready var _bar: ProgressBar = %Bar
@onready var _status: Label = %Status
@onready var _time: Label = %Time
@onready var _cable: CableView = %Cable
@onready var _click: KeyClick = $KeyClick

var _fill_style: StyleBoxFlat
var _tween: Tween
## Plug sliding back after a cancel: the hold's drain is not followed.
var _retracting: bool = false
## Plug seated: no more fill updates.
var _done: bool = false
## Bumped on every open and close, so an old timer or tween does nothing.
var _session: int = 0


func _ready() -> void:
	visible = false
	_fill_style = (_bar.get_theme_stylebox(&"fill") as StyleBoxFlat).duplicate()
	_bar.add_theme_stylebox_override(&"fill", _fill_style)
	hold.started.connect(open)
	hold.cancelled.connect(_on_cancelled)
	hold.completed.connect(_on_completed)
	hold.progress_changed.connect(_on_progress)
	Events.player_died.connect(_on_player_died)
	GameState.state_changed.connect(_on_state_changed)


func is_open() -> bool:
	return visible


func open() -> void:
	if GameState.current != GameState.Phase.PLAYING:
		return
	if visible and not _retracting:
		return
	_session += 1
	_kill_tween()
	_retracting = false
	_done = false
	visible = true
	_cable.connected = false
	_status.text = linking_text
	_on_progress(0.0)
	opened.emit()


func close() -> void:
	if not visible:
		return
	_session += 1
	_kill_tween()
	_retracting = false
	_done = false
	visible = false
	_cable.ratio = 0.0
	_cable.connected = false
	closed.emit()


func _on_progress(ratio: float) -> void:
	if not visible or _retracting or _done:
		return
	_bar.value = ratio
	_fill_style.bg_color = fill_start.lerp(fill_end, ratio)
	_time.text = "%.1fs" % ((1.0 - ratio) * hold.hold_time)
	_cable.ratio = ratio


## Let go early: the plug slides back, then the panel closes.
func _on_cancelled() -> void:
	if not visible or _done:
		return
	_retracting = true
	_kill_tween()
	# A new open or a close kills the tween, so its close never runs late.
	_tween = create_tween()
	_tween.tween_property(_cable, ^"ratio", 0.0, retract_time * _cable.ratio)
	_tween.tween_callback(close)


func _on_completed() -> void:
	if not visible:
		return
	_on_progress(1.0)
	_done = true
	_status.text = connected_text
	_time.text = "0.0s"
	_cable.connected = true
	_click.play("\n")
	var session := _session
	await get_tree().create_timer(complete_time).timeout
	if session == _session:
		close()


func _on_player_died() -> void:
	hold.cancel()
	close()


func _on_state_changed(_previous: GameState.Phase, current: GameState.Phase) -> void:
	if current != GameState.Phase.PLAYING:
		hold.cancel()
		close()


func _kill_tween() -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
	_tween = null
