class_name TerminalCommands
extends RefCounted
## A group of shell commands (12.1). The Shell asks each group which names it handles and
## hands it the arguments; the group reads and changes the VirtualSystem and returns the
## text to print. Messages copy the real tools' wording (C3).

var sys: VirtualSystem
## Text the command before a "|" printed; the Shell sets it. A command given no file reads it.
var stdin: String = ""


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


## The text of the named files, or the piped-in text when none is named:
## {"text": String, "errors": PackedStringArray} with `cmd: name: No such file...` lines.
func read_inputs(cmd: String, names: PackedStringArray) -> Dictionary:
	if names.is_empty():
		var piped := stdin + "\n" if stdin != "" and not stdin.ends_with("\n") else stdin
		return {"text": piped, "errors": PackedStringArray()}
	var parts: PackedStringArray = []
	var errors: PackedStringArray = []
	for n in names:
		var path := sys.resolve(n)
		if sys.is_file(path):
			parts.append(String(sys.files[path].content))
		elif sys.is_dir(path):
			errors.append("%s: %s: Is a directory" % [cmd, n])
		else:
			errors.append("%s: %s: No such file or directory" % [cmd, n])
	return {"text": "".join(parts), "errors": errors}
