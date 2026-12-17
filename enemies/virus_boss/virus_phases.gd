class_name VirusPhases
extends Node
## The Virus boss's fight phase (9.3), kept above the state machine (x, 16 Dec 2026: one flat
## StateMachine, the phase is a value the states read when they pick an attack).
## Phase 1 at full HP, 2 below the first threshold, 3 below the second. Only goes up, so a
## heal never takes the boss back a phase; reset() is for a fresh fight.

## Sent once per phase change. A hard hit can skip a phase (1 -> 3); then only 3 is sent.
signal phase_changed(phase: int)

@export var health: HealthComponent
## HP shares (0..1) where the next phase starts, highest first (x: 66 % and 33 %).
@export var thresholds: PackedFloat32Array = PackedFloat32Array([0.66, 0.33])

var phase: int = 1


func _ready() -> void:
	if health != null:
		health.damaged.connect(_on_damaged)


## Phase for an HP share: 1 plus the number of thresholds at or above it.
func phase_for(hp_share: float) -> int:
	var p := 1
	for t in thresholds:
		if hp_share <= t:
			p += 1
	return p


func last_phase() -> int:
	return thresholds.size() + 1


func reset() -> void:
	phase = 1


func _on_damaged(current_hp: int, max_hp: int) -> void:
	if max_hp <= 0 or current_hp <= 0:
		return  # death is the Dead state's business, not a phase
	var next := phase_for(float(current_hp) / float(max_hp))
	if next > phase:
		phase = next
		phase_changed.emit(phase)
