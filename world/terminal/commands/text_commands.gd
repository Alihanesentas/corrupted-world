extends TerminalCommands
## Text (12.11 logs, pipes): grep [-i] [-v] [-n] [-E] pattern [file...], echo, whoami, hostname.
## grep also reads what the command before a pipe printed (`ps aux | grep virus`).

## Text the command before a "|" printed; the Shell sets it, grep reads it when no file is named.
var stdin: String = ""


func handles() -> PackedStringArray:
	return ["grep", "echo", "whoami", "hostname"]


func run(name: String, args: PackedStringArray) -> String:
	match name:
		"grep": return _grep(args)
		"echo": return " ".join(args)
		"whoami": return sys.scenario.user
		"hostname": return sys.scenario.hostname
	return ""


func _grep(args: PackedStringArray) -> String:
	var parsed := split_flags(args)
	var flags: String = parsed[0]
	var words: PackedStringArray = parsed[1]
	if words.is_empty():
		return "Usage: grep [OPTION]... PATTERNS [FILE]..."
	var pattern := words[0]
	var regex := RegEx.new()
	var source := pattern if "E" in flags else _basic_to_extended(pattern)
	if "i" in flags:
		source = "(?i)" + source
	if regex.compile(source) != OK:
		return "grep: Invalid regular expression"
	var out: PackedStringArray = []
	var files := words.slice(1)
	if files.is_empty():
		_match_lines(stdin, regex, flags, "", out)
	for f in files:
		var path := sys.resolve(f)
		if sys.is_file(path):
			_match_lines(String(sys.files[path].content), regex, flags, f + ":" if files.size() > 1 else "", out)
		elif sys.is_dir(path):
			out.append("grep: %s: Is a directory" % f)
		else:
			out.append("grep: %s: No such file or directory" % f)
	return "\n".join(out)


static func _match_lines(text: String, regex: RegEx, flags: String, prefix: String, out: PackedStringArray) -> void:
	var n := 0
	for line in text.split("\n"):
		n += 1
		var hit := regex.search(line) != null
		if hit != ("v" in flags):
			out.append(prefix + (str(n) + ":" if "n" in flags else "") + line)


## Basic patterns treat + ? | ( ) { } as plain characters, like grep without -E.
static func _basic_to_extended(pattern: String) -> String:
	var out := ""
	for c in pattern:
		out += "\\" + c if c in "+?|(){}" else c
	return out
