class_name RepairTerminal
extends Node
## A region's repair terminal (7.1). With a `scenario` (12.6-12.8) the key opens a teaching
## shell and its `commit` repairs; without one, holding the key for its HoldInteract's hold_time
## sends Events.region_repaired (RegionState keeps the flag, the HUD shows it); while held, the
## screen and the floor light fill from white toward the region's colour, letting go early
## drains them back and nothing happens. It works once: then its Interactable is off and the
## screen keeps the region's calm colour. A floor light around it (white, then the region's
## colour) makes it readable from afar under the ASCII filter, where the small screen alone
## is only a few glyph cells. Put it under the terminal prop, beside its Interactable.

## The terminal was used (or started repaired).
signal repaired

## The region this terminal repairs: &"memory", &"network" or &"storage".
@export var region_id: StringName = &"memory"
@export var interactable: Interactable
## Hold-to-use for the key (7 s). Empty: repairs on the press.
@export var hold: HoldInteract
## Prompt verb while the region is still broken: "[E] Hold to repair".
@export var action_text: String = "Hold to repair"
## The teaching task (12.6-12.8, C1). Set: the key opens a shell on `shell_panel` instead of the
## hold, and the shell's `commit` (the task's goal met) is what repairs the region.
@export var scenario: TerminalScenario
## Prompt verb in shell mode: "[E] Open terminal".
@export var shell_action_text: String = "Open terminal"
## The screen the shell runs on (the RepairPanel). Needed with a scenario.
@export var shell_panel: RepairPanel
## The screen that glows and changes colour once repaired. Empty: no change.
@export var screen: MeshInstance3D
## Screen material after the repair (the region's colour). Empty: the screen keeps its look.
@export var repaired_material: StandardMaterial3D
## Screen glow while the region is broken (emission energy). The ASCII filter turns a small
## screen into one glyph cell, so it must glow well over the shared material's 2.0 to be seen.
@export_range(0.0, 16.0, 0.1) var screen_energy: float = 6.0
## Screen glow after the repair, so the region's colour still reads under the filter.
@export_range(0.0, 16.0, 0.1) var repaired_energy: float = 5.0

@export_group("Floor light")
## Light that pools on the floor around the terminal. Empty: no light. Its colour follows
## the screen: the broken screen's colour first, repaired_material's colour after the repair.
@export var floor_light: OmniLight3D
## Brightness of the pool.
@export_range(0.0, 16.0, 0.05) var light_energy: float = 8.0
## Radius of the pool in metres. Keep it inside the platform the terminal stands on.
@export_range(0.5, 10.0, 0.1) var light_range: float = 3.0
## Debug: the region counts as repaired from the start (the signal goes out one frame in).
@export var start_repaired: bool = false

var _repaired: bool = false
## A shell commit waits for the region's expert to approve its PR (x 19 Dec 2026, decision a).
var pr_open: bool = false
var _pr_number: int = 0
static var _next_pr: int = 1
## The screen's own glowing copy, filled toward repaired_material while the key is held.
var _screen_glow: StandardMaterial3D
var _broken_color: Color = Color.WHITE


func _ready() -> void:
	interactable.action_text = action_text
	if scenario and shell_panel:
		interactable.action_text = shell_action_text
		if hold:
			hold.enabled = false
		interactable.interacted.connect(_on_shell_key)
		shell_panel.committed.connect(_on_shell_committed)
	elif hold:
		hold.completed.connect(repair)
		hold.progress_changed.connect(_on_hold_progress)
	else:
		interactable.interacted.connect(_on_interacted)
	var broken := screen.get_active_material(0) if screen else null
	_light_screen(broken, screen_energy)
	_light_floor(broken)
	if floor_light:
		_broken_color = floor_light.light_color
	if start_repaired:
		repair.call_deferred()


func is_repaired() -> bool:
	return _repaired


## Repairs the region; does nothing the second time.
func repair() -> void:
	if _repaired:
		return
	_repaired = true
	interactable.enabled = false
	if hold:
		hold.enabled = false
	if repaired_material:
		_light_screen(repaired_material, repaired_energy)
		_light_floor(repaired_material)
	repaired.emit()
	Events.region_repaired.emit(region_id)


func _on_interacted(_actor: Node3D) -> void:
	repair()


## The shell's `commit` opens a repair PR (x 19 Dec 2026, decision a). The region's expert is
## the reviewer: with its task done the PR merges at once and the region is repaired; while
## it is not, the PR waits and merges the moment the expert finishes (Events.expert_finished).
func _on_shell_committed() -> void:
	if _repaired or pr_open:
		return
	_pr_number = _next_pr
	_next_pr += 1
	var reviewer := _reviewer()
	if reviewer == null:
		repair()
		return
	pr_open = true
	Events.repair_pr_opened.emit(region_id, "PR #%d repair-%s opened: waiting for the %s's review"
		% [_pr_number, region_id, String(reviewer.get(&"display_name"))])
	if not Events.expert_finished.is_connected(_on_expert_finished):
		Events.expert_finished.connect(_on_expert_finished)


func _on_expert_finished(region: StringName) -> void:
	if region != region_id or not pr_open:
		return
	pr_open = false
	Events.repair_pr_opened.emit(region_id, "PR #%d repair-%s approved and merged"
		% [_pr_number, region_id])
	repair()


## The region's expert while its task is not done (it reviews the PR), else null.
func _reviewer() -> Node:
	if not is_inside_tree():
		return null
	for e in get_tree().get_nodes_in_group(&"expert"):
		if e.get(&"region_id") == region_id and not e.get(&"is_done"):
			return e
	return null


func _on_shell_key(_actor: Node3D) -> void:
	if not _repaired:
		shell_panel.open_shell(scenario)


## The fill while the key is held: screen and floor light from the broken white toward the
## region's colour (and from screen_energy toward repaired_energy); drains back on a cancel.
func _on_hold_progress(ratio: float) -> void:
	if _repaired or repaired_material == null:
		return
	var color := _broken_color.lerp(repaired_material.emission, ratio)
	if _screen_glow:
		_screen_glow.albedo_color = color
		_screen_glow.emission = color
		_screen_glow.emission_energy_multiplier = lerpf(screen_energy, repaired_energy, ratio)
	if floor_light:
		floor_light.light_color = color


## Puts a copy of `material` on the screen with the given glow: the shared .tres stays as it is.
func _light_screen(material: Material, energy: float) -> void:
	var base := material as StandardMaterial3D
	if screen == null or base == null:
		return
	var lit := base.duplicate() as StandardMaterial3D
	lit.emission_enabled = true
	lit.emission_energy_multiplier = energy
	screen.material_override = lit
	_screen_glow = lit


## Sets the floor light's size and strength, coloured like `material` (its glow colour).
func _light_floor(material: Material) -> void:
	if floor_light == null:
		return
	floor_light.omni_range = light_range
	floor_light.light_energy = light_energy
	var base := material as StandardMaterial3D
	if base:
		floor_light.light_color = base.emission if base.emission_enabled else base.albedo_color
