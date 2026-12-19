class_name Shell
extends RefCounted
## The fake shell's interpreter (12.1): splits a typed line into words (quotes and one-way
## pipes), runs the command group that owns the name, keeps the history and completes words
## on Tab. The screen and the keys live in the terminal panel; this class only turns text
## into text, so it can be tested headless.

## `clear` was typed: the screen empties.
signal cleared
## `exit` was typed: the panel closes.
signal exited
## `commit` found every goal condition met: the task is done.
signal committed
## `circuit` was typed on a node with a circuit panel: the panel switches to its puzzles.
signal circuit_requested(puzzles: Array[CircuitPuzzle])

var sys: VirtualSystem
var history: PackedStringArray = []
var committed_once: bool = false
var _groups: Array[TerminalCommands] = []
var _text: TerminalCommands
var _history_at: int = 0
var _hint_at: int = 0


func _init(scenario: TerminalScenario) -> void:
	sys = VirtualSystem.new(scenario)
	_text = preload("res://world/terminal/commands/text_commands.gd").new(sys)
	for script: GDScript in [preload("res://world/terminal/commands/file_commands.gd"),
			preload("res://world/terminal/commands/process_commands.gd"),
			preload("res://world/terminal/commands/network_commands.gd"),
			preload("res://world/terminal/commands/disk_commands.gd"),
			preload("res://world/terminal/commands/db_commands.gd")]:
		_groups.append(script.new(sys))
	_groups.append(_text)


## "repair@memory-node:~$ "
func prompt() -> String:
	var where := sys.cwd
	if where == sys.scenario.home or where.begins_with(sys.scenario.home + "/"):
		where = "~" + where.substr(sys.scenario.home.length())
	return "%s@%s:%s$ " % [sys.scenario.user, sys.scenario.hostname, where]


## Runs one typed line and returns what it prints.
func run(line: String) -> String:
	line = line.strip_edges()
	_history_at = history.size()
	if line == "":
		return ""
	if history.is_empty() or history[-1] != line:
		history.append(line)
	_history_at = history.size()
	var output := ""
	for part in _pipeline(line):
		_text.stdin = output
		output = _run_one(_words(part))
	_text.stdin = ""
	return output


func _run_one(words: PackedStringArray) -> String:
	if words.is_empty():
		return ""
	var name := words[0]
	var args := words.slice(1)
	match name:
		"help": return ShellManual.HELP
		"man": return _man(args)
		"clear":
			cleared.emit()
			return ""
		"exit", "logout", "quit":
			exited.emit()
			return ""
		"hint": return _hint()
		"commit": return _commit()
		"circuit":
			if sys.scenario.circuit.is_empty():
				return "circuit: this node has no circuit panel"
			circuit_requested.emit(sys.scenario.circuit)
			return ""
		"history":
			var out: PackedStringArray = []
			for i in history.size():
				out.append("%5d  %s" % [i + 1, history[i]])
			return "\n".join(out)
	if name.begins_with("./") or name.begins_with("/") or name.begins_with("~/"):
		return _group_for("./").run("./", PackedStringArray([name]))
	var group := _group_for(name)
	if group != null:
		return group.run(name, args)
	var close := closest_command(name)
	if close != "":
		return "%s: command not found. Did you mean '%s'?" % [name, close]
	return "%s: command not found" % name


func _group_for(name: String) -> TerminalCommands:
	for g in _groups:
		if name in g.handles():
			return g
	return null


func _man(args: PackedStringArray) -> String:
	if args.is_empty():
		return "What manual page do you want?\nFor example, try 'man kill'."
	var page := args[0]
	if sys.scenario.man_pages.has(page):
		return String(sys.scenario.man_pages[page])
	if ShellManual.PAGES.has(page):
		return String(ShellManual.PAGES[page])
	return "No manual entry for %s" % page


func _hint() -> String:
	var hints := open_hints()
	var total := sys.scenario.hints.size()
	if total == 0:
		return "No hints here."
	var source := sys.scenario.clue_source if sys.scenario.clue_source != "" else "someone nearby"
	if hints.is_empty():
		return "hint: no clues yet. Ask %s how this is fixed." % source
	var text := hints[mini(_hint_at, hints.size() - 1)]
	_hint_at += 1
	var out := "hint %d/%d: %s" % [mini(_hint_at, hints.size()), total, text]
	if _hint_at >= hints.size() and hints.size() < total:
		out += "\n(%d more clue(s) with %s)" % [total - hints.size(), source]
	return out


## The hints whose clue card was found (all of them when the scenario has no clue_ids).
func open_hints() -> PackedStringArray:
	var ids := sys.scenario.clue_ids
	if ids.is_empty():
		return sys.scenario.hints
	var out: PackedStringArray = []
	for i in sys.scenario.hints.size():
		if i >= ids.size() or ids[i] == "" or ClueBook.has(StringName(ids[i])):
			out.append(sys.scenario.hints[i])
	return out


func _commit() -> String:
	var left := TerminalGoal.unmet(sys)
	if not left.is_empty():
		return "commit: rejected\n  " + "\n  ".join(left)
	if committed_once:
		return "commit: nothing to commit, working tree clean"
	committed_once = true
	LearnedLog.add(sys.scenario.chapter, sys.scenario.learned)
	committed.emit()
	return "[%s %s] repair verified\n commit: system restored" % [sys.scenario.hostname,
		String(sys.scenario.hostname).sha256_text().substr(0, 7)]


## Up arrow: the line before the one shown ("" past the oldest keeps the oldest).
func history_older() -> String:
	if history.is_empty():
		return ""
	_history_at = maxi(_history_at - 1, 0)
	return history[_history_at]


## Down arrow: the next line, then an empty line after the newest.
func history_newer() -> String:
	_history_at = mini(_history_at + 1, history.size())
	return history[_history_at] if _history_at < history.size() else ""


## Every name a player can type first.
func command_names() -> PackedStringArray:
	var names: PackedStringArray = ["help", "man", "clear", "exit", "hint", "commit", "history"]
	if not sys.scenario.circuit.is_empty():
		names.append("circuit")
	for g in _groups:
		for n in g.handles():
			if n != "./":
				names.append(n)
	names.sort()
	return names


## The command a mistyped name most likely meant ("" if nothing is close).
func closest_command(name: String) -> String:
	var best := ""
	var best_score := 0.45
	for n in command_names():
		var score := name.similarity(n)
		if score > best_score:
			best = n
			best_score = score
	return best


## The parts between "|" signs that are not inside quotes.
static func _pipeline(line: String) -> PackedStringArray:
	var parts: PackedStringArray = []
	var part := ""
	var quote := ""
	for c in line:
		if quote == "" and c == "|":
			parts.append(part)
			part = ""
			continue
		if quote == "" and (c == "\"" or c == "'"):
			quote = c
		elif c == quote:
			quote = ""
		part += c
	parts.append(part)
	return parts


## Splits on spaces, keeping "quoted text" and 'quoted text' together.
static func _words(line: String) -> PackedStringArray:
	var out: PackedStringArray = []
	var word := ""
	var quote := ""
	var has_word := false
	for c in line:
		if quote != "":
			if c == quote:
				quote = ""
			else:
				word += c
		elif c == "\"" or c == "'":
			quote = c
			has_word = true
		elif c == " " or c == "\t":
			if has_word or word != "":
				out.append(word)
			word = ""
			has_word = false
		else:
			word += c
	if has_word or word != "":
		out.append(word)
	return out
