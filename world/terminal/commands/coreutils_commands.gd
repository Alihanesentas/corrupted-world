extends TerminalCommands
## Everyday coreutils (12.1, "a real Linux shell", x 19 Dec 2026): head, tail, wc, sort, uniq,
## find, mkdir, touch, cp, mv, tee, which, uname, date, basename, dirname, less and more.
## Each reads files or, with none named, what the command before a pipe printed, and prints
## the real tool's wording, so `ps aux | sort -rnk4 | head -3` style lines work.


func handles() -> PackedStringArray:
	return ["head", "tail", "wc", "sort", "uniq", "find", "mkdir", "touch", "cp", "mv", "tee",
		"which", "uname", "date", "basename", "dirname", "less", "more"]


func run(name: String, args: PackedStringArray) -> String:
	match name:
		"head", "tail": return _head_tail(name, args)
		"wc": return _wc(args)
		"sort": return _sort(args)
		"uniq": return _uniq(args)
		"find": return _find(args)
		"mkdir": return _mkdir(args)
		"touch": return _touch(args)
		"cp", "mv": return _copy(name, args)
		"tee": return _tee(args)
		"which": return _which(args)
		"uname": return _uname(args)
		"date": return "Sat Dec 19 09:00:00 UTC 2026"
		"basename": return args[0].trim_suffix("/").get_file() if not args.is_empty() \
			else "basename: missing operand"
		"dirname": return _dirname(args)
		"less", "more":
			var input := read_inputs(name, args)
			return _joined(_lines(input.text), input.errors)
	return ""


## The lines of `text` without the empty one a final newline leaves.
static func _lines(text: String) -> PackedStringArray:
	if text == "":
		return PackedStringArray()
	return text.trim_suffix("\n").split("\n")


static func _joined(lines: PackedStringArray, errors: PackedStringArray) -> String:
	return "\n".join(errors + lines)


## head/tail [-n N | -N] [file...]: the first (last) 10 lines, or N.
func _head_tail(name: String, args: PackedStringArray) -> String:
	var count := 10
	var names: PackedStringArray = []
	var i := 0
	while i < args.size():
		var a := args[i]
		if a == "-n" and i + 1 < args.size():
			count = int(args[i + 1])
			i += 1
		elif a.begins_with("-n") and a.substr(2).is_valid_int():
			count = int(a.substr(2))
		elif a.begins_with("-") and a.substr(1).is_valid_int():
			count = int(a.substr(1))
		elif a.begins_with("-") and a.length() > 1:
			return "%s: invalid option -- '%s'" % [name, a.substr(1, 1)]
		else:
			names.append(a)
		i += 1
	var input := read_inputs(name, names)
	var lines := _lines(input.text)
	lines = lines.slice(0, count) if name == "head" else lines.slice(maxi(0, lines.size() - count))
	return _joined(lines, input.errors)


## wc [-l] [-w] [-c] [file]: lines, words and bytes ("  3  12  80 file").
func _wc(args: PackedStringArray) -> String:
	var parsed := split_flags(args)
	var flags: String = parsed[0]
	var names: PackedStringArray = parsed[1]
	var input := read_inputs("wc", names)
	if not input.errors.is_empty():
		return "\n".join(input.errors)
	var text: String = input.text
	var counts: Array[int] = []
	var all := flags == ""
	if all or "l" in flags:
		counts.append(text.count("\n") + (1 if text != "" and not text.ends_with("\n") else 0))
	if all or "w" in flags:
		var words := 0
		for w in text.replace("\n", " ").replace("\t", " ").split(" ", false):
			words += 1
		counts.append(words)
	if all or "c" in flags:
		counts.append(text.to_utf8_buffer().size())
	var cells: PackedStringArray = []
	for c in counts:
		cells.append(("%7d" % c) if counts.size() > 1 else str(c))
	var out := " ".join(cells)
	return out + (" " + names[0] if not names.is_empty() else "")


## sort [-r] [-n] [-u] [-k N] [file]: lines in order (-n numbers, -k by the Nth column).
func _sort(args: PackedStringArray) -> String:
	var flags := ""
	var key := 0
	var names: PackedStringArray = []
	var i := 0
	while i < args.size():
		var a := args[i]
		if a == "-k" and i + 1 < args.size():
			key = int(args[i + 1].get_slice(",", 0))
			i += 1
		elif a.begins_with("-"):
			var rest := a.substr(1)
			var k := rest.find("k")
			if k >= 0:
				key = int(rest.substr(k + 1).get_slice(",", 0))
				rest = rest.substr(0, k)
			flags += rest
		else:
			names.append(a)
		i += 1
	var input := read_inputs("sort", names)
	var lines := _lines(input.text)
	var numeric := "n" in flags
	var arr: Array = Array(lines)
	arr.sort_custom(func(a: String, b: String) -> bool:
		var x := _field(a, key)
		var y := _field(b, key)
		if numeric:
			return x.to_float() < y.to_float() if x.to_float() != y.to_float() else a < b
		return x < y if x != y else a < b)
	if "r" in flags:
		arr.reverse()
	var out := PackedStringArray(arr)
	if "u" in flags:
		out = _uniq_lines(out, false)
	return _joined(out, input.errors)


## The Nth blank-separated column (1-based); the whole line for 0.
static func _field(line: String, key: int) -> String:
	if key <= 0:
		return line
	var cols := line.split(" ", false)
	return cols[key - 1] if key - 1 < cols.size() else ""


## uniq [-c] [file]: drops a line equal to the one above it (-c counts them).
func _uniq(args: PackedStringArray) -> String:
	var parsed := split_flags(args)
	var input := read_inputs("uniq", parsed[1])
	return _joined(_uniq_lines(_lines(input.text), "c" in parsed[0]), input.errors)


static func _uniq_lines(lines: PackedStringArray, count: bool) -> PackedStringArray:
	var out: PackedStringArray = []
	var last := ""
	var n := 0
	for i in lines.size() + 1:
		if i < lines.size() and n > 0 and lines[i] == last:
			n += 1
			continue
		if n > 0:
			out.append(("%7d %s" % [n, last]) if count else last)
		if i < lines.size():
			last = lines[i]
			n = 1
	return out


## find [path] [-name PATTERN] [-type f|d]: every file and folder under path.
func _find(args: PackedStringArray) -> String:
	var start := "."
	var pattern := ""
	var kind := ""
	var i := 0
	while i < args.size():
		match args[i]:
			"-name", "-iname":
				pattern = args[i + 1] if i + 1 < args.size() else ""
				i += 1
			"-type":
				kind = args[i + 1] if i + 1 < args.size() else ""
				i += 1
			_:
				if args[i].begins_with("-"):
					return "find: unknown predicate `%s'" % args[i]
				start = args[i]
		i += 1
	var root := sys.resolve(start)
	if not sys.is_dir(root) and not sys.is_file(root):
		return "find: '%s': No such file or directory" % start
	var out: PackedStringArray = []
	_walk(root, start.trim_suffix("/") if start != "/" else "", pattern, kind, out)
	return "\n".join(out)


func _walk(path: String, shown: String, pattern: String, kind: String, out: PackedStringArray) -> void:
	var is_dir := sys.is_dir(path)
	var name := path.get_file() if path != "/" else "/"
	var shown_path := shown if shown != "" else "/"
	if (pattern == "" or name.match(pattern)) and (kind == "" or (kind == "d") == is_dir):
		out.append(shown_path)
	if not is_dir:
		return
	for entry in sys.list_dir(path):
		var bare := entry.trim_suffix("/")
		var child := ("/" if path == "/" else path + "/") + bare
		_walk(child, shown + "/" + bare, pattern, kind, out)


## mkdir [-p] dir...: a new empty folder (-p: parents too, no error if it is there).
func _mkdir(args: PackedStringArray) -> String:
	var parsed := split_flags(args)
	var names: PackedStringArray = parsed[1]
	if names.is_empty():
		return "mkdir: missing operand"
	var out: PackedStringArray = []
	for n in names:
		var path := sys.resolve(n)
		if sys.is_dir(path) or sys.is_file(path):
			if not "p" in parsed[0]:
				out.append("mkdir: cannot create directory '%s': File exists" % n)
			continue
		if not sys.is_dir(path.get_base_dir()) and not "p" in parsed[0]:
			out.append("mkdir: cannot create directory '%s': No such file or directory" % n)
			continue
		if sys.is_root_owned(path + "/"):
			out.append("mkdir: cannot create directory '%s': Permission denied" % n)
			continue
		var walk := ""
		for part in path.split("/", false):
			walk += "/" + part
			if not sys.is_dir(walk):
				sys.dirs.append(walk)
	return "\n".join(out)


## touch file...: an empty file if there is none.
func _touch(args: PackedStringArray) -> String:
	if args.is_empty():
		return "touch: missing file operand"
	var out: PackedStringArray = []
	for n in args:
		var path := sys.resolve(n)
		if sys.is_file(path) or sys.is_dir(path):
			continue
		if not sys.is_dir(path.get_base_dir()):
			out.append("touch: cannot touch '%s': No such file or directory" % n)
		elif sys.is_root_owned(path):
			out.append("touch: cannot touch '%s': Permission denied" % n)
		else:
			sys.files[path] = {"content": "", "mode": VirtualSystem.MODE_FILE}
	return "\n".join(out)


## cp/mv src dst: a file to a file or into a folder (mv also renames folders).
func _copy(name: String, args: PackedStringArray) -> String:
	var parsed := split_flags(args)
	var names: PackedStringArray = parsed[1]
	if names.size() < 2:
		return "%s: missing destination file operand after '%s'" % [name, names[0]] \
			if names.size() == 1 else "%s: missing file operand" % name
	var dest := sys.resolve(names[-1])
	var out: PackedStringArray = []
	for n in names.slice(0, names.size() - 1):
		var src := sys.resolve(n)
		var target := dest + "/" + src.get_file() if sys.is_dir(dest) else dest
		if sys.is_dir(src):
			if name == "cp" and not ("r" in parsed[0] or "R" in parsed[0]):
				out.append("cp: -r not specified; omitting directory '%s'" % n)
				continue
			for f in sys.files_under(src):
				_place(f, target + f.substr(src.length()), name == "mv")
			if name == "mv":
				sys.dirs.erase(src)
			continue
		if not sys.is_file(src):
			out.append("%s: cannot stat '%s': No such file or directory" % [name, n])
		elif sys.is_root_owned(target) or (name == "mv" and sys.is_root_owned(src)):
			out.append("%s: cannot %s '%s': Permission denied"
				% [name, "move" if name == "mv" else "create regular file", n])
		elif not sys.is_dir(target.get_base_dir()):
			out.append("%s: cannot %s '%s': No such file or directory"
				% [name, "move" if name == "mv" else "create regular file", names[-1]])
		else:
			_place(src, target, name == "mv")
	return "\n".join(out)


func _place(src: String, target: String, move: bool) -> void:
	sys.files[target] = (sys.files[src] as Dictionary).duplicate()
	if move:
		sys.files.erase(src)


## tee [-a] file: prints what came through the pipe and writes it to the file too.
func _tee(args: PackedStringArray) -> String:
	var parsed := split_flags(args)
	var text := stdin + ("\n" if stdin != "" else "")
	for n: String in parsed[1]:
		var path := sys.resolve(n)
		if sys.is_root_owned(path):
			return "tee: %s: Permission denied" % n
		var old := String(sys.files[path].content) if sys.is_file(path) and "a" in parsed[0] else ""
		sys.files[path] = {"content": old + text, "mode": VirtualSystem.MODE_FILE}
	return stdin


## which name...: where the command lives (/usr/bin/name), nothing for an unknown one.
func _which(args: PackedStringArray) -> String:
	var out: PackedStringArray = []
	for n in args:
		for dir in ["/usr/bin/", "/bin/"]:
			if sys.is_file(dir + n):
				out.append(dir + n)
				break
	return "\n".join(out)


## uname [-a] [-s] [-n] [-r] [-m].
func _uname(args: PackedStringArray) -> String:
	var flags: String = split_flags(args)[0]
	var parts := {"s": "Linux", "n": sys.scenario.hostname, "r": "6.6.0-corrupted",
		"v": "#1 SMP PREEMPT_DYNAMIC", "m": "x86_64", "o": "GNU/Linux"}
	if flags == "":
		return "Linux"
	if "a" in flags:
		flags = "snrvmo"
	var out: PackedStringArray = []
	for f in "snrvmo":
		if f in flags:
			out.append(parts[f])
	return " ".join(out)


func _dirname(args: PackedStringArray) -> String:
	if args.is_empty():
		return "dirname: missing operand"
	var d := args[0].trim_suffix("/").get_base_dir()
	return d if d != "" else "."
