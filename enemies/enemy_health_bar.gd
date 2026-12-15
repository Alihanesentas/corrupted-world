class_name EnemyHealthBar
extends Node3D
## World-space HP bar for one enemy (5.8): a small terminal-style bar `[######....]` hanging
## under a point above the head. Drawn as a 2D label on its own CanvasLayer (over the ASCII
## pass, under the menus and the F1 debug view) and placed with unproject_position, so it
## stays readable with the ASCII filter on. Not tied to DebugAI.
## Hidden at full HP; a hit shows it for visible_time seconds. Text and colour change only
## when the HealthComponent signals; while hidden nothing runs per frame.

## The enemy's HP. If empty, a sibling named HealthComponent is used.
@export var health: HealthComponent

@export_group("Placement")
## Height of the anchor point above the enemy's feet, in metres. The bar hangs below it
## (the F1 debug label sits above the same kind of point, so the two never overlap).
@export var head_offset: float = 2.0
## Extra screen shift in pixels, applied after centring under the anchor.
@export var screen_offset: Vector2 = Vector2(0.0, 4.0)
## Canvas layer: above the ASCII pass (10), below inventory (20), pause/victory (30), F1 (100).
@export var layer: int = 15

@export_group("Look")
## Cells between the brackets.
@export_range(2, 40) var cells: int = 10
@export var fill_char: String = "#"
@export var empty_char: String = "."
## Adds `30/50` after the bar.
@export var show_numbers: bool = false
## Null means the default theme font.
@export var font: Font
@export var font_size: int = 14
## Dark outline keeps the bar readable over the ASCII view.
@export var outline_size: int = 5
@export var outline_color: Color = Color.BLACK
@export var color: Color = Color(0.72, 0.92, 0.74)
@export var low_color: Color = Color(1.0, 0.3, 0.35)
## Below this share of max HP the bar turns low_color. 0 = never.
@export_range(0.0, 1.0, 0.05) var low_ratio: float = 0.3

@export_group("Timing")
## Seconds the bar stays after the last hit.
@export_range(0.5, 30.0, 0.5) var visible_time: float = 4.0
## Seconds of the white flash on a hit. 0 = no flash.
@export_range(0.0, 1.0, 0.05) var flash_time: float = 0.2

var _layer: CanvasLayer
var _label: Label
var _hide_timer: Timer
var _flash_tween: Tween


func _ready() -> void:
	position = Vector3.UP * head_offset
	set_process(false)
	if health == null:
		health = get_parent().get_node_or_null(^"HealthComponent") as HealthComponent
	if health == null:
		push_warning("EnemyHealthBar on %s: no HealthComponent" % get_parent().name)
		return
	_make_label()
	health.damaged.connect(_on_damaged)
	health.healed.connect(_on_healed)
	health.died.connect(_hide)
	# Deferred: the enemy's _ready sets max_hp from its data after this node's _ready, without a signal.
	_write.call_deferred(health.current_hp, health.max_hp)


## True while the bar is shown (it may still be off screen behind the camera).
func is_shown() -> bool:
	return _layer != null and _layer.visible


## The bar as it is written now, e.g. `[######....]`.
func get_text() -> String:
	return _label.text if _label != null else ""


## Current text colour: color or low_color.
func get_color() -> Color:
	return _label.self_modulate if _label != null else color


## The layer and label are children of this node, so they go with the enemy when it is freed.
func _make_label() -> void:
	_layer = CanvasLayer.new()
	_layer.name = "BarLayer"
	_layer.layer = layer
	_layer.visible = false
	add_child(_layer)
	var settings := LabelSettings.new()
	settings.font = font
	settings.font_size = font_size
	settings.outline_size = outline_size
	settings.outline_color = outline_color
	_label = Label.new()
	_label.name = "Bar"
	_label.label_settings = settings
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_label)
	_hide_timer = Timer.new()
	_hide_timer.name = "HideTimer"
	_hide_timer.one_shot = true
	_hide_timer.timeout.connect(_hide)
	add_child(_hide_timer)


func _on_damaged(current_hp: int, max_hp: int) -> void:
	_write(current_hp, max_hp)
	if current_hp <= 0:
		return  # died follows and hides the bar.
	_flash()
	_show()


func _on_healed(current_hp: int, max_hp: int) -> void:
	_write(current_hp, max_hp)
	if current_hp >= max_hp:
		_hide()
	else:
		_show()


func _write(current_hp: int, max_hp: int) -> void:
	if _label == null:
		return
	var text := AsciiBar.bar_text(current_hp, max_hp, cells, fill_char, empty_char)
	if show_numbers:
		text += " %d/%d" % [current_hp, max_hp]
	_label.text = text
	var low := low_ratio > 0.0 and float(current_hp) / float(maxi(max_hp, 1)) < low_ratio
	_label.self_modulate = low_color if low else color


func _flash() -> void:
	if flash_time <= 0.0:
		return
	if _flash_tween != null:
		_flash_tween.kill()
	_label.modulate = Color(2.0, 2.0, 2.0)
	_flash_tween = create_tween()
	_flash_tween.tween_property(_label, ^"modulate", Color.WHITE, flash_time)


func _show() -> void:
	_layer.visible = true
	_hide_timer.start(visible_time)
	_follow_head()
	set_process(true)


func _hide() -> void:
	if _layer == null:
		return
	_layer.visible = false
	_hide_timer.stop()
	set_process(false)


## Only while shown: keep the label under the head point on screen.
func _process(_delta: float) -> void:
	_follow_head()


func _follow_head() -> void:
	var camera := get_viewport().get_camera_3d()
	var on_screen := camera != null and not camera.is_position_behind(global_position)
	_label.visible = on_screen
	if on_screen:
		_label.position = camera.unproject_position(global_position) - Vector2(_label.size.x * 0.5, 0.0) + screen_offset
