class_name CircuitPuzzle
extends Resource
## One logic circuit to finish on the circuit panel (12.1, 12.2): fixed wires, empty gate slots
## the player fills, and the truth table the output must match. A new puzzle is a new .tres.

## Shown as "CHAPTER NN // TITLE" above the drawing.
@export var chapter: String = "CHAPTER 01 // LOGIC GATES"
## What solving it teaches, in one line, for the victory screen (12.17). Puzzles of one chapter
## share a line: the last solved one's text stays.
@export var learned: String = ""
## What the circuit should do, in plain words (one or two lines).
@export_multiline var brief: String = ""
## Input names, most significant first: the table counts 00, 01, 10, 11 in this order.
@export var inputs: PackedStringArray = ["A", "B"]
## Each slot: {"name": "G1", "in": ["A", "B"], "gates": ["AND", "OR"]}. "in" names inputs or
## earlier slots; NOT uses only the first wire. The last slot drives the output.
@export var slots: Array[Dictionary] = []
## The wanted output for each row of the table, "0001" for AND of two inputs.
@export var expected: String = ""
## The drawing. {G1} marks where a slot's gate is printed (7 characters wide, "[ AND ]").
@export_multiline var diagram: String = ""
## Shown one at a time with H, from vague to exact.
@export var hints: PackedStringArray = []
