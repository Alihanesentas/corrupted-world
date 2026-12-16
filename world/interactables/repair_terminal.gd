class_name RepairTerminal
extends Node
## A region's repair terminal (7.1). Interact on it sends Events.region_repaired (RegionState
## keeps the flag, the HUD shows it). It works once: then its Interactable is off and the
## screen takes the region's calm colour. A floor light around it (white, then the region's
## colour) makes it readable from afar under the ASCII filter, where the small screen alone
## is only a few glyph cells. Put it under the terminal prop, beside its Interactable.

## The terminal was used (or started repaired).
signal repaired

## The region this terminal repairs: &"memory", &"network" or &"storage".
@export var region_id: StringName = &"memory"
@export var interactable: Interactable
## Prompt verb while the region is still broken: "[E] Repair".
@export var action_text: String = "Repair"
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


func _ready() -> void:
	interactable.action_text = action_text
	interactable.interacted.connect(_on_interacted)
	var broken := screen.get_active_material(0) if screen else null
	_light_screen(broken, screen_energy)
	_light_floor(broken)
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
	if repaired_material:
		_light_screen(repaired_material, repaired_energy)
		_light_floor(repaired_material)
	repaired.emit()
	Events.region_repaired.emit(region_id)


func _on_interacted(_actor: Node3D) -> void:
	repair()


## Puts a copy of `material` on the screen with the given glow: the shared .tres stays as it is.
func _light_screen(material: Material, energy: float) -> void:
	var base := material as StandardMaterial3D
	if screen == null or base == null:
		return
	var lit := base.duplicate() as StandardMaterial3D
	lit.emission_enabled = true
	lit.emission_energy_multiplier = energy
	screen.material_override = lit


## Sets the floor light's size and strength, coloured like `material` (its glow colour).
func _light_floor(material: Material) -> void:
	if floor_light == null:
		return
	floor_light.omni_range = light_range
	floor_light.light_energy = light_energy
	var base := material as StandardMaterial3D
	if base:
		floor_light.light_color = base.emission if base.emission_enabled else base.albedo_color
