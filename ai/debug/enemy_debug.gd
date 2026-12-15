class_name EnemyDebug
extends Node3D
## AI debug view for one enemy (3.8), driven by the DebugAI autoload (F1). Shows a 2D label
## above the head with the current state, the previous one, suspicion and (Worms) the swarm's
## mode; on the FULL level also the sight cone, hearing circle, alarm ring and swarm ring.
## Works on any enemy with state_machine and perception (Bug, Worm, later Trojan).
## Nothing is made while the view is off; the text changes only when a signal fires.

## Height of the label's anchor above the enemy's feet, in metres.
@export var head_offset: float = 2.0

@export_group("Shown")
@export var show_previous_state: bool = true
@export var show_suspicion: bool = true
## Only for enemies with a swarm (Worm).
@export var show_swarm_mode: bool = true

@export_group("Look")
## Null means the default theme font.
@export var font: Font
@export var font_size: int = 16
## Dark outline keeps the text readable over the ASCII view.
@export var outline_size: int = 6
@export var outline_color: Color = Color.BLACK
@export var text_color: Color = Color(0.85, 0.95, 1.0)
## Text colour while the enemy is alerted (sees the target).
@export var alerted_color: Color = Color(1.0, 0.4, 0.3)
## Suspicion can change every sight check; the text is rewritten at most this often (seconds).
@export_range(0.0, 1.0, 0.05) var text_refresh_interval: float = 0.1

var _parts_found: bool = false
var _state_machine: StateMachine
var _perception: Perception
var _alarm: EnemyAlarm
var _swarm: WormSwarm
var _label: Label
## Sight cone, hearing circle and last heard spot; made on the first FULL level.
var _drawer: PerceptionDebug
var _dirty: bool = false
var _refresh_left: float = 0.0


func _ready() -> void:
	position = Vector3.UP * head_offset
	set_process(false)


func _enter_tree() -> void:
	DebugAI.level_changed.connect(_on_level_changed)
	# Deferred: the enemy's own @onready fields are set after this node's _ready.
	_on_level_changed.call_deferred(DebugAI.level)


func _exit_tree() -> void:
	DebugAI.level_changed.disconnect(_on_level_changed)
	if _label != null:
		_label.queue_free()
		_label = null


func _on_level_changed(_level: int) -> void:
	if not is_inside_tree():
		return
	var on: bool = DebugAI.shows_labels()
	if on:
		_find_parts()
	if on and _label == null:
		_make_label()
	if _label != null:
		_label.visible = on
		if on:
			_refresh_text()
	set_process(on and _label != null)
	_show_drawings(DebugAI.shows_drawings())


## FULL level: perception drawing, alarm ring and swarm ring markers.
func _show_drawings(on: bool) -> void:
	if on and _drawer == null and _perception != null and not _has_drawer(_perception):
		_drawer = PerceptionDebug.new()
		_drawer.perception = _perception
		_perception.add_child(_drawer)
	if _drawer != null:
		_drawer.visible = on
	if _alarm != null:
		_alarm.debug_forced = on
	if _swarm != null:
		_swarm.debug_forced = on


## A test scene may already draw this perception from the Inspector; do not draw it twice.
func _has_drawer(perception: Perception) -> bool:
	for child in perception.get_children():
		if child is PerceptionDebug:
			return true
	return false


## Only while on: follow the head on screen, and write the text if a signal asked for it.
func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	var on_screen := camera != null and not camera.is_position_behind(global_position)
	_label.visible = on_screen
	if on_screen:
		_label.position = camera.unproject_position(global_position) - Vector2(_label.size.x * 0.5, _label.size.y)
	_refresh_left = maxf(_refresh_left - delta, 0.0)
	if _dirty and _refresh_left <= 0.0:
		_refresh_text()


## Reads the enemy's parts once; any of them may be missing (a future enemy type).
func _find_parts() -> void:
	if _parts_found:
		return
	_parts_found = true
	var body := get_parent()
	_state_machine = body.get("state_machine") as StateMachine
	_perception = body.get("perception") as Perception
	_alarm = body.get("alarm") as EnemyAlarm
	_swarm = body.get("swarm") as WormSwarm


func _make_label() -> void:
	var body := get_parent()
	var settings := LabelSettings.new()
	settings.font = font
	settings.font_size = font_size
	settings.outline_size = outline_size
	settings.outline_color = outline_color
	_label = Label.new()
	_label.name = "%s_debug" % body.name
	_label.label_settings = settings
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	DebugAI.labels_root.add_child(_label)
	# A new state is shown at once; suspicion waits for the refresh interval.
	if _state_machine != null:
		_state_machine.state_changed.connect(_refresh_text.unbind(2))
	if _perception != null:
		_perception.suspicion_changed.connect(_mark_dirty.unbind(1))
		_perception.target_spotted.connect(_refresh_text.unbind(1))
		_perception.target_lost.connect(_refresh_text.unbind(1))
	if _swarm != null:
		for s: Signal in [_swarm.swarm_alerted, _swarm.swarm_searching, _swarm.wander_moved]:
			s.connect(_mark_dirty.unbind(1))


func _mark_dirty() -> void:
	_dirty = true


func _refresh_text() -> void:
	_dirty = false
	_refresh_left = text_refresh_interval
	if _label == null:
		return
	var lines: PackedStringArray = []
	if _state_machine != null:
		var line := String(_state_machine.get_current_name())
		if show_previous_state and _state_machine.previous_state != &"":
			line += " <- %s" % _state_machine.previous_state
		lines.append(line)
	if show_suspicion and _perception != null:
		lines.append("suspicion %.2f" % _perception.suspicion)
	if show_swarm_mode and _swarm != null:
		lines.append("swarm: %s" % _swarm.mode_name())
	_label.text = "\n".join(lines)
	var alerted := _perception != null and _perception.is_alerted
	_label.self_modulate = alerted_color if alerted else text_color
