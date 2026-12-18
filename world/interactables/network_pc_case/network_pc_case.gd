extends RepairTerminal
## Use the terminal's completion signal and objective type, with three separate holds.
## With a `scenario` (12.7, C1) the third cable only boots the PC: its shell opens on
## `shell_panel`, and the routing task's `commit` is what repairs the region.

const CABLES := ["power", "data", "GPU"]
const CableDisplay := preload("res://world/interactables/network_pc_case/cable_panel.gd")
@onready var display: CableDisplay = $"../CablePanel/Display"
@export var boot_time: float = 0.8
@export var fan_speed: float = 9.0
@onready var points: Array[Node] = $"../Points".get_children()
@onready var fans: Array[Node3D] = [$"../Model/Fan0", $"../Model/Fan1", $"../Model/Fan2"]
@onready var hum: AudioStreamPlayer3D = $"../FanHum"
@onready var panel: CanvasLayer = $"../Progress"
@onready var message: Label = $"../Progress/Box/Stack/Message"
@onready var bar: ProgressBar = $"../Progress/Box/Stack/Bar"
@onready var counter: Label = $"../Progress/Box/Stack/Counter"
var holds: Array[HoldInteract] = []
var areas: Array[Interactable] = []
var done: int = 0
var inserting: bool = false
var speed: float = 0.0
var _booted: bool = false


func _ready() -> void:
	# Do not bind the base terminal's single hold or its monitor.
	set_process(false)
	# Keep normal camera visibility and restrict the service lights to the case.
	for part: Node in $"../Model".find_children("*", "MeshInstance3D", true, false):
		(part as MeshInstance3D).set_layer_mask_value(10, true)
	for i in points.size():
		var area: Interactable = points[i].get_node("Interactable")
		var timer: HoldInteract = points[i].get_node("Hold")
		areas.append(area)
		holds.append(timer)
		area.action_text = "Connect %s cable" % CABLES[i]
		area.focus_changed.connect(_focus_changed.bind(i))
		timer.started.connect(_show_panel.bind(i))
		timer.cancelled.connect(display.close_panel)
		timer.progress_changed.connect(_progress.bind(i))
		timer.completed.connect(_insert.bind(i))
	interactable = areas.back()
	display.dismissed.connect(_select_next)
	Events.player_damaged.connect(_damaged)
	Events.player_died.connect(_cancel_current)
	GameState.state_changed.connect(_phase_changed)
	if scenario and shell_panel:
		shell_panel.committed.connect(repair)
	_select_next()


func _show_panel(i: int) -> void:
	if i == done and not inserting:
		panel.visible = false
		display.open_panel(i, holds[i], "[E] Hold to connect %s cable   ·   3 s" % CABLES[i])


func _select_next() -> void:
	for i in points.size():
		var available := i == done and not inserting
		holds[i].enabled = available and not display.visible
		points[i].next = available
	_refresh_display()


func _focus_changed(on: bool, i: int) -> void:
	# Replace the generic E prompt with one local display, including blocked steps.
	if on and done < points.size():
		areas[i].prompt.hide_prompt()
	_refresh_display()


func _refresh_display() -> void:
	panel.visible = false
	if display.visible or done >= points.size():
		return
	for i in areas.size():
		if not areas[i].is_focused():
			continue
		panel.visible = true
		counter.text = "REPAIRED  %d/%d" % [done, points.size()]
		bar.visible = i == done
		bar.value = 1.0 if inserting else holds[i].ratio
		if inserting:
			message.text = "Connecting %s cable..." % CABLES[done]
		elif i == done:
			message.text = "[E] Hold to connect %s cable   ·   3 s" % CABLES[i]
		else:
			message.text = "Connect the %s cable first" % CABLES[done]
		return


func _progress(ratio: float, i: int) -> void:
	if i == done and not inserting:
		bar.value = ratio


func _insert(i: int) -> void:
	if i != done or inserting:
		return
	inserting = true
	display.complete()
	_select_next()
	await points[i].connect_plug()
	done += 1
	inserting = false
	areas[i].enabled = false
	_select_next()
	if done == points.size():
		_cables_done()


## All three seated: the PC boots. With a scenario its shell opens after boot_time (the last
## cable's point reopens it as "[E] Open terminal"); without one the region is repaired at once.
func _cables_done() -> void:
	_boot()
	if not (scenario and shell_panel):
		repair()
		return
	interactable.action_text = shell_action_text
	interactable.enabled = true
	interactable.interacted.connect(_on_shell_key)
	# Let the fans spin up first, so the boot reads before the screen covers the game.
	await get_tree().create_timer(boot_time).timeout
	if not is_repaired():
		shell_panel.open_shell(scenario)


func repair() -> void:
	if done != points.size() or is_repaired():
		return
	super.repair()
	_boot()


## Fans spin up, the hum starts and the case light comes on (once).
func _boot() -> void:
	if _booted:
		return
	_booted = true
	set_process(true)
	hum.play()
	var boot := create_tween().set_parallel()
	boot.tween_property(self, "speed", fan_speed, boot_time)
	boot.tween_property(floor_light, "light_energy", light_energy, boot_time)


func _process(delta: float) -> void:
	for fan in fans:
		fan.rotate_z(speed * delta)


func _damaged(_hp: int, _maximum: int) -> void:
	_cancel_current()


func _phase_changed(_old: GameState.Phase, phase: GameState.Phase) -> void:
	if phase != GameState.Phase.PLAYING:
		_cancel_current()


func _cancel_current() -> void:
	if done < holds.size() and not inserting:
		holds[done].cancel()
	display.close_panel()
