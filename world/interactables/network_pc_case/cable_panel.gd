extends "res://world/interactables/network_pc_case/panel_diagrams.gd"
## Draw the active cable's repair monitor above the ASCII pass.

signal dismissed
signal automatic_ready(index: int)
const TITLES := ["POWER SUPPLY", "DISK INTERFACE", "GRAPHICS CARD"]
const SUCCESS := ["POWER CONNECTED", "DATA LINK OK", "GPU ONLINE"]
const CONNECTING := ["Connecting ATX 24 pin power cable...", "Connecting data cable...", "Connecting GPU cable..."]
const TINT := [Color("ffce68"), Color("67eaff"), Color("94ffa2")]
@export var success_time: float = 1.0
@export_range(0.5, 6.0, 0.1) var automatic_time: float = 3.0
var automatic: bool = false
const PanelSound := preload("res://world/interactables/network_pc_case/panel_sound.gd")
@onready var sound: PanelSound = $Sound
var active_hold: HoldInteract
var index: int = 0
var caption: String
var finished: bool = false
var remaining: float = 0.0


func _ready() -> void:
	set_process(false)
	set_process_input(false)


func open_automatic(i: int) -> void:
	automatic = true
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	open_panel(i, null, CONNECTING[i])


func open_panel(i: int, timer: HoldInteract, prompt: String) -> void:
	index = i
	active_hold = timer
	caption = prompt
	finished = false
	elapsed = 0.0
	spin = 0.0
	fill = 0.0 if automatic else timer.ratio
	accent = TINT[i]
	show()
	set_process(true)
	set_process_input(true)
	sound.start_clip(i, fill, automatic_time if automatic else timer.hold_time)
	queue_redraw()


func complete() -> void:
	if not visible:
		return
	finished = true
	fill = 1.0
	remaining = success_time
	sound.stop()


func close_panel() -> void:
	if not visible:
		return
	hide()
	set_process(false)
	set_process_input(false)
	sound.stop()
	active_hold = null
	if automatic:
		automatic = false
		process_mode = Node.PROCESS_MODE_INHERIT
		get_tree().paused = false
	dismissed.emit()


func _input(event: InputEvent) -> void:
	if automatic:
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		if not finished:
			active_hold.cancel()
		close_panel()


func _process(delta: float) -> void:
	elapsed += delta
	if finished:
		remaining -= delta
		if remaining <= 0:
			close_panel()
			return
	elif automatic:
		fill = minf(1.0, elapsed / automatic_time)
		if fill >= 1.0:
			automatic_ready.emit(index)
	else:
		fill = active_hold.ratio
	spin += delta * (0.45 + 12.0 * fill * fill)
	queue_redraw()


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0, size / Vector2(1000, 560))
	box(0, 0, 1000, 560, Color("363d39"))
	box(3, 3, 994, 554, Color("1b1e1c"))
	box(16, 16, 968, 404, Color("070e0c"))
	for x in range(26, 980, 28):
		line(x, 79, x, 399, Color("10211b"), 1)
	for y in range(79, 401, 28):
		line(25, y, 975, y, Color("10211b"), 1)
	write(42, 56, "NET  /  0%d    %s" % [index + 1, TITLES[index]], 22, accent)
	write(797, 55, "ONLINE" if finished else "CONNECTING", 18, GREEN)
	draw_circle(Vector2(950, 48), 6, GREEN)
	line(39, 74, 961, 74, DIM, 2)
	match index:
		0: power_view()
		1: data_view()
		2: gpu_view()
	for y in range(17, 418, 4):
		line(17, y, 982, y, Color(0, 0, 0, 0.11), 1)
	box(18, 432, 964, 110, Color("111815"))
	write(44, 470, SUCCESS[index] if finished else caption, 23, GREEN if finished else WHITE)
	write(766, 470, "REPAIRED %d/3" % (index + int(finished)), 20, accent)
	box(45, 492, 790, 20, DIM)
	box(45, 492, 790 * fill, 20, GREEN if finished else accent)
	write(862, 510, "%3d%%" % int(fill * 100), 21, WHITE)
