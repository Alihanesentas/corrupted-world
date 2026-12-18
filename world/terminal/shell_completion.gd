class_name ShellCompletion
extends RefCounted
## Tab completion for the fake shell (12.1): the first word from the command names, the
## others from the files and folders of the folder they point into.


## The line with its last word completed as far as every match agrees, and the matches.
static func complete(shell: Shell, line: String) -> Dictionary:
	var cut := line.rfind(" ") + 1
	var word := line.substr(cut)
	var before := line.substr(0, cut)
	var first := before.strip_edges() == "" and not word.begins_with("./") and not word.begins_with("/")
	var options: PackedStringArray = shell.command_names() if first else _paths(shell.sys, word)
	var matches: PackedStringArray = []
	for o in options:
		if o.begins_with(word):
			matches.append(o)
	if matches.is_empty():
		return {"line": line, "matches": matches}
	var common := matches[0]
	for m in matches:
		while not m.begins_with(common):
			common = common.substr(0, common.length() - 1)
	# One match that is not a folder ends the word with a space.
	if matches.size() == 1 and not common.ends_with("/"):
		common += " "
	return {"line": before + common, "matches": matches}


## Candidates for a path word: "src/ma" lists src/ and keeps the "src/" part in front.
static func _paths(sys: VirtualSystem, word: String) -> PackedStringArray:
	var slash := word.rfind("/")
	var head := word.substr(0, slash + 1)
	var folder := sys.resolve(head if head != "" else ".")
	var out: PackedStringArray = []
	if not sys.is_dir(folder):
		return out
	for entry in sys.list_dir(folder):
		out.append(head + entry)
	return out
