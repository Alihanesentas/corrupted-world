class_name BuildPuzzle
extends CircuitPuzzle
## A circuit the player builds from nothing (x 19 Dec 2026, "the player should make the adder
## himself, not pick"): gate_count empty gates, each with a gate type and two input wires
## to choose, and outputs to wire to any input or gate. Nothing is drawn in advance; the
## truth table checks every output. Solved on the same circuit panel (CircuitScreen).

## Output names, e.g. ["S", "C"] for a half adder.
@export var outputs: PackedStringArray = ["OUT"]
## Wanted column per output, rows counted like CircuitPuzzle.expected: {"S": "0110"}.
@export var targets: Dictionary = {}
## Gates the player may place.
@export var gate_count: int = 2
## Gate types to choose from.
@export var allowed: PackedStringArray = ["AND", "OR", "XOR", "NOT", "NAND", "NOR"]
