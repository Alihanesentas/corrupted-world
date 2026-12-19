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

## Error wording that makes a command count as failed (bash and coreutils spellings).
const FAIL_MARKS: PackedStringArray = ["command not found", "No such file or directory",
	"Permission denied", "invalid option", "missing operand", "cannot ", "syntax error",
	"Is a directory", "Not a directory", "commit: rejected", "Usage:", "usage:", "Error:",
	"Unreachable", "100% packet loss", "No such process"]

## Commands that live inside bash, so they have no file in /usr/bin (`which cd` finds nothing).
const BUILTINS: PackedStringArray = ["cd", "exit", "history", "hint", "commit", "circuit",
	"export", "unset", "help", "sh", "bash"]

## A word like NAME=value is an assignment, not a command.
static var _ASSIGN := RegEx.create_from_string("^[A-Za-z_][A-Za-z0-9_]*=")

var sys: VirtualSystem
var history: PackedStringArray = []
var committed_once: bool = false
var _groups: Array[TerminalCommands] = []
var _text: TerminalCommands
var _history_at: int = 0
var _hint_at: int = 0
## `$?`: 0 when the last pipeline worked, 1 when it failed.
var last_status: int = 0
## Variables set with `export NAME=value` or `NAME=value`.
var variables: Dictionary = {}


func _init(scenario: TerminalScenario) -> void:
	sys = VirtualSystem.new(scenario)
	_text = preload("res://world/terminal/commands/text_commands.gd").new(sys)
	for script: GDScript in [preload("res://world/terminal/commands/file_commands.gd"),
			preload("res://world/terminal/commands/process_commands.gd"),
			preload("res://world/terminal/commands/network_commands.gd"),
			preload("res://world/terminal/commands/disk_commands.gd"),
			preload("res://world/terminal/commands/db_commands.gd"),
			preload("res://world/terminal/commands/coreutils_commands.gd")]:
		_groups.append(script.new(sys))
	_groups.append(_text)
	var programs: PackedStringArray = []
	for n in command_names():
		if n not in BUILTINS:
			programs.append(n)
	sys.install_commands(programs)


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
	var printed: PackedStringArray = []
	var ok := true
	for step in ShellParser.split_list(line):
		if (step.op == "&&" and not ok) or (step.op == "||" and ok):
			continue
		if step.text == "":
			if step.op != "" or printed.is_empty():
				return "bash: syntax error near unexpected token `%s'" % (step.op if step.op != "" else ";")
			continue
		var result := _run_pipeline(step.text)
		ok = result.ok
		last_status = 0 if ok else 1
		if result.text != "":
			printed.append(result.text)
	return "\n".join(printed)


## One pipeline with its redirection: {"text": what it prints, "ok": its exit status}.
func _run_pipeline(text: String) -> Dictionary:
	var redirect := ShellParser.split_redirect(text)
	var output := ""
	var words: PackedStringArray = []
	sys.refresh_proc()
	for part in _pipeline(redirect.text):
		for g in _groups:
			g.stdin = output
		words = ShellParser.expand(part, sys, environment())
		output = _run_one(words)
	for g in _groups:
		g.stdin = ""
	var ok := not failed(output, words)
	if redirect.target == "" and ">" not in text:
		return {"text": output, "ok": ok}
	if not ok:
		return {"text": output, "ok": false}
	var error := _write(redirect.target, output, redirect.append)
	return {"text": error, "ok": error == ""}


## `> file` / `>> file`: what the command printed goes into the file instead of the screen.
func _write(target: String, output: String, append: bool) -> String:
	if target == "":
		return "bash: syntax error near unexpected token `newline'"
	var path := sys.resolve(target)
	if sys.is_dir(path):
		return "bash: %s: Is a directory" % target
	if not sys.is_dir(path.get_base_dir()):
		return "bash: %s: No such file or directory" % target
	if sys.is_root_owned(path):
		return "bash: %s: Permission denied" % target
	var text := output + "\n" if output != "" else ""
	if append and sys.is_file(path):
		sys.files[path].content = String(sys.files[path].content) + text
	elif sys.is_file(path):
		sys.files[path].content = text
	else:
		sys.files[path] = {"content": text, "mode": VirtualSystem.MODE_FILE}
	return ""


## The variables `$NAME` reads: the fixed login ones, `export`ed ones and `$?`.
func environment() -> Dictionary:
	var env := {"HOME": sys.scenario.home, "USER": sys.scenario.user,
		"LOGNAME": sys.scenario.user, "HOSTNAME": sys.scenario.hostname, "PWD": sys.cwd,
		"OLDPWD": sys.previous_dir, "SHELL": "/bin/bash", "TERM": "xterm-256color",
		"PATH": "/usr/local/bin:/usr/bin:/bin", "LANG": "C.UTF-8", "?": str(last_status)}
	env.merge(variables, true)
	return env


## Whether a command's output reads as an error (the fake commands return only text, so the
## exit status for `&&`, `||` and `$?` comes from bash's own error wording). grep finding
## nothing also fails, as the real one does.
static func failed(output: String, words: PackedStringArray) -> bool:
	if output == "" and not words.is_empty() and words[0] in ["grep", "which", "pgrep", "false"]:
		return true
	for mark in FAIL_MARKS:
		if output.contains(mark):
			return true
	return false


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
		"export": return _export(args)
		"env", "printenv": return _env(args)
		"unset":
			for a in args:
				variables.erase(a)
			return ""
		"true", "false", ":": return ""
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
	if _ASSIGN.search(name) != null:
		return _export(words)
	for dir in ["/usr/bin/", "/bin/"]:
		if name.begins_with(dir) and sys.is_file(name) and name.get_file() in command_names():
			var real := words.duplicate()
			real[0] = "bash" if name.get_file() == "sh" else name.get_file()
			return _run_one(real)
	if name.begins_with("./") or name.begins_with("/") or name.begins_with("~/"):
		return _group_for("./").run("./", PackedStringArray([name]))
	var group := _group_for(name)
	if group != null:
		return group.run(name, args)
	var close := closest_command(name)
	if close != "":
		return "%s: command not found. Did you mean '%s'?" % [name, close]
	return "%s: command not found" % name


## `export NAME=value ...` (and a bare `NAME=value`): later `$NAME` reads it. With no
## arguments it lists the exported ones the way bash does.
func _export(args: PackedStringArray) -> String:
	if args.is_empty():
		var out: PackedStringArray = []
		var env := environment()
		var names := env.keys()
		names.sort()
		for n in names:
			if n != "?":
				out.append("declare -x %s=\"%s\"" % [n, env[n]])
		return "\n".join(out)
	for a in args:
		var eq := a.find("=")
		if eq > 0:
			variables[a.substr(0, eq)] = a.substr(eq + 1)
		elif _ASSIGN.search(a + "=") == null:
			return "bash: export: `%s': not a valid identifier" % a
	return ""


func _env(args: PackedStringArray) -> String:
	var env := environment()
	if not args.is_empty():
		return str(env[args[0]]) if env.has(args[0]) else ""
	var out: PackedStringArray = []
	var names := env.keys()
	names.sort()
	for n in names:
		if n != "?":
			out.append("%s=%s" % [n, env[n]])
	return "\n".join(out)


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
	var names: PackedStringArray = ["help", "man", "clear", "exit", "hint", "commit", "history",
		"export", "env", "printenv", "unset", "true", "false"]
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
