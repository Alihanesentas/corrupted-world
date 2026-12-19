class_name TerminalScenario
extends Resource
## One terminal's virtual machine (12.1): its files, processes and network, the goal that ends
## the task and the hints. A new terminal task is a new .tres, not new code.

## Shown as "CHAPTER NN // TITLE"; with `learned` it gives the victory screen's line (12.17).
@export var chapter: String = ""
## What this task teaches, in one line, recorded when `commit` finishes it.
@export var learned: String = ""
@export var hostname: String = "memory-node"
@export var user: String = "repair"
## Starting directory (absolute).
@export var home: String = "/home/repair"

@export_group("Files")
## Absolute path -> file text. Folders come from the paths.
@export var files: Dictionary = {}
## Paths that start executable (+x); every other file starts rw-r--r--.
@export var executables: PackedStringArray = []
## Script path -> what it prints when it runs. Running one counts for "ran:<path>".
@export var scripts: Dictionary = {}
## Path -> size in bytes, for files far bigger than their text (logs, dumps); `ls -l`, `du`
## and `df` use it (12.16). A file not listed is as big as its text.
@export var sizes: Dictionary = {}
## The disk's size in bytes for `df` (0: df finds no disk).
@export var disk_size: int = 0
## Paths owned by root: `ls -l` shows root, `rm` (also `rm -r` on a folder above) refuses them
## with "Permission denied", so a careless delete cannot ruin the task.
@export var protected: PackedStringArray = []
## Tables `sqlite3` reads: database path -> {table: {"columns": [...], "rows": [[...], ...]}}.
## The path must also be in `files` (its text is what `cat` shows: binary noise).
@export var databases: Dictionary = {}

@export_group("Processes")
## Each one: {"pid": int, "user": String, "cpu": float, "mem": float, "cmd": String}.
@export var processes: Array[Dictionary] = []
## Processes that only die to SIGKILL (-9); a plain kill (SIGTERM) leaves them running.
@export var stubborn: PackedStringArray = []

@export_group("Network")
## Host name -> IP address (ping and traceroute take either).
@export var hosts: Dictionary = {}
## Starting routes, "<net>/<bits> via <gateway>"; "default via <gateway>" for the rest.
@export var routes: PackedStringArray = []
## Gateways that really forward traffic -> the nets each one reaches ("a.b.c.d/bits"; an empty
## list reaches everything). A route through any other gateway goes nowhere.
@export var live_gateways: Dictionary = {}
## Target IP -> the hops on the way to it, "<ip> <name>" each, the last one the target.
@export var hops: Dictionary = {}

@export_group("Circuit")
## Puzzles the `circuit` command opens on the circuit panel, solved one after another.
@export var circuit: Array[CircuitPuzzle] = []
@export_group("Task")
## Every condition must hold for `commit` to finish the task (any order of commands works):
## "killed:<process name>", "reachable:<host or ip>", "ran:<script path>", "exec:<path>",
## "missing:<path>", "solved:circuit".
@export var goal: PackedStringArray = []
## Shown one at a time by `hint`, from vague to exact.
@export var hints: PackedStringArray = []
## The clue card (ClueBook id) each hint needs, in the same order as `hints`. Empty: every hint
## is open, as before. A hint whose card is missing stays hidden until an NPC task gives it.
@export var clue_ids: PackedStringArray = []
## Who knows the missing hints, for `hint` to point at ("the MEMORY EXPERT").
@export var clue_source: String = ""
## Command -> manual text, on top of the built-in pages.
@export var man_pages: Dictionary = {}
## First lines on the screen.
@export_multiline var motd: String = ""
