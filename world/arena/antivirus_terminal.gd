class_name AntivirusTerminal
extends Node
## The antivirus terminal in the Core arena (9.3, decision 3). While the Virus fight runs, a
## player who holds the antivirus signature can press [E] on it once: the Virus forgets what it
## learned (its weapon resistance and dodge reading start over). It is offered only when it
## would do something: fight on, signature held, something learned. BossArena arms it when the
## fight starts and re-arms it when the fight resets (the player died). Put it under the
## terminal prop, beside its Interactable, like RepairTerminal.

## The signature was used on the boss.
signal used

@export var boss: VirusBoss
@export var interactable: Interactable
## Prompt verb: "[E] Run antivirus".
@export var action_text: String = "Run antivirus"
## The screen that glows while the terminal can be used. Empty: no glow change.
@export var screen: MeshInstance3D
## Screen glow while usable and after use (emission energy, see RepairTerminal for why so high).
@export_range(0.0, 16.0, 0.1) var ready_energy: float = 6.0
@export_range(0.0, 16.0, 0.1) var spent_energy: float = 0.6
## Debug: count the signature as held even before 7.1 gives the flag.
@export var debug_has_signature: bool = false

var _armed: bool = false
var _spent: bool = false


func _ready() -> void:
	interactable.action_text = action_text
	interactable.enabled = false
	interactable.interacted.connect(_on_interacted)
	if boss == null:
		boss = _find_boss()
	if boss == null:
		push_warning("AntivirusTerminal: no VirusBoss found, the terminal stays off")
		return
	if not boss.is_node_ready():
		await boss.ready
	boss.habits.counts_changed.connect(_refresh)
	_refresh()


## The boss when the exported scene lost the `boss` link (seen in the macOS/Linux export of
## core.tscn, x 19 Dec 2026): the nearest VirusBoss among the ancestors' children.
func _find_boss() -> VirusBoss:
	var node: Node = get_parent()
	while node:
		for child in node.get_children():
			if child is VirusBoss:
				return child
		node = node.get_parent()
	return null


## The one place that reads the signature flag. 7.1 (y) is to give RegionState a
## has_signature() method; until then only the debug switch counts.
func has_signature() -> bool:
	if debug_has_signature:
		return true
	return RegionState.has_method(&"has_signature") and bool(RegionState.call(&"has_signature"))


## A new fight attempt: one use again.
func arm() -> void:
	_armed = true
	_spent = false
	_refresh()


## Fight over (won or reset): nothing to use it on.
func disarm() -> void:
	_armed = false
	_refresh()


func is_spent() -> bool:
	return _spent


## Usable right now: fight on, not used this attempt, signature held, something learned.
func can_use() -> bool:
	if boss == null or not _armed or _spent or not has_signature():
		return false
	var habits := boss.habits
	return not habits.learned_weapon.is_empty() or not habits.learned_dodge.is_empty()


func _on_interacted(_actor: Node3D) -> void:
	if not can_use():
		return
	_spent = true
	boss.habits.forget()
	used.emit()
	_refresh()


func _refresh() -> void:
	var usable := can_use()
	interactable.enabled = usable
	_light(ready_energy if usable else spent_energy)


func _light(energy: float) -> void:
	if screen == null:
		return
	if screen.material_override == null:
		var base := screen.get_active_material(0) as StandardMaterial3D
		if base == null:
			return
		screen.material_override = base.duplicate()
	var lit := screen.material_override as StandardMaterial3D
	if lit:
		lit.emission_enabled = true
		lit.emission_energy_multiplier = energy
