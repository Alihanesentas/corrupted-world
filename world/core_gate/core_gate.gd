class_name CoreGate
extends Node3D
## The gate between the Hub and the Core (12.3, chapter 02 "chaining gates"). Three lamps show
## the regions as bits: A = Memory, B = Network, C = Storage, 1 once repaired (RegionState).
## Its logic starts unwired: [E] opens the circuit panel, where the player chains two gates so
## the output is 1 only at 111, (A AND B) AND C. Once wired and every lamp is 1 the gate slides
## down and opens the enemies' HubCoreGate path. The live formula above it shows the values.

## The circuit got wired (the puzzle passed). ObjectiveTracker listens.
signal wired

@export var regions: Array[StringName] = [&"memory", &"network", &"storage"]
@export var puzzle: CircuitPuzzle
@export var lamp_on: Color = Color(0.4, 1.0, 0.45)
@export var lamp_off: Color = Color(1.0, 0.3, 0.25)

var is_wired: bool = false

@onready var barrier: SlidingBarrier = $Barrier
@onready var interactable: Interactable = $Wire
@onready var panel: RepairPanel = $RepairPanel
@onready var logic: Label3D = $Logic
@onready var lamps: Array[Label3D] = [$Lamps/A, $Lamps/B, $Lamps/C]


func _ready() -> void:
	add_to_group(&"core_gate")
	RegionState.region_flag_set.connect(_on_region_flag_set)
	interactable.interacted.connect(_on_interacted)
	panel.committed.connect(_on_wired)
	refresh()


## The lamps as bits, in A, B, C order.
func bits() -> Array[bool]:
	var out: Array[bool] = []
	for region in regions:
		out.append(RegionState.is_repaired(region))
	return out


## What the wired circuit outputs now: (A AND B) AND C. Always false before it is wired.
func output() -> bool:
	var b := bits()
	return is_wired and (b[0] and b[1]) and b[2]


func is_open() -> bool:
	return barrier.phase != SlidingBarrier.Phase.CLOSED


## Opens the circuit panel (what [E] does; tests call it directly).
func open_circuit() -> void:
	if is_wired or puzzle == null:
		return
	var puzzles: Array[CircuitPuzzle] = [puzzle]
	panel.open_circuit(puzzles)


## Lamps, formula and the gate itself from the current bits.
func refresh() -> void:
	var b := bits()
	var letters := ["A", "B", "C"]
	for i in lamps.size():
		lamps[i].text = "%s=%d\n%s" % [letters[i], int(b[i]), String(regions[i]).to_upper()]
		lamps[i].modulate = lamp_on if b[i] else lamp_off
	if is_wired:
		logic.text = "(A AND B) AND C\n(%d AND %d) AND %d = %d" \
			% [int(b[0]), int(b[1]), int(b[2]), int(output())]
	else:
		logic.text = "GATE LOGIC: NOT WIRED\n[E] wire it"
	interactable.enabled = not is_wired
	if output():
		barrier.open()


func _on_interacted(_actor: Node3D) -> void:
	open_circuit()


func _on_wired() -> void:
	if is_wired:
		return
	is_wired = true
	refresh()
	wired.emit()


func _on_region_flag_set(_region_id: StringName) -> void:
	refresh()
