class_name TerminalCommands
extends RefCounted
## A group of shell commands (12.1). The Shell asks each group which names it handles and
## hands it the arguments; the group reads and changes the VirtualSystem and returns the
## text to print. Messages copy the real tools' wording (C3).

var sys: VirtualSystem


func _init(system: VirtualSystem) -> void:
	sys = system


## Command names this group answers.
func handles() -> PackedStringArray:
	return []


## Runs one command; returns what it prints ("" for nothing).
func run(_name: String, _args: PackedStringArray) -> String:
	return ""


## Flags ("-la" -> "l", "a") and the other words, kept apart.
static func split_flags(args: PackedStringArray) -> Array:
	var flags := ""
	var rest: PackedStringArray = []
	for a in args:
		if a.begins_with("-") and a.length() > 1 and not a.substr(1).is_valid_int():
			flags += a.substr(1)
		else:
			rest.append(a)
	return [flags, rest]
