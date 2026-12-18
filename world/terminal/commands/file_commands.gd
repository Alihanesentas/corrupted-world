extends TerminalCommands
## Files and folders (12.8, 12.9): ls, cd, pwd, cat, chmod, rm, sha256sum and running a
## script (./repair.sh, sh repair.sh, bash repair.sh).


func handles() -> PackedStringArray:
	return ["ls", "cd", "pwd", "cat", "chmod", "rm", "sha256sum", "sh", "bash", "./"]


func run(name: String, args: PackedStringArray) -> String:
	match name:
		"ls": return _ls(args)
		"cd": return _cd(args)
		"pwd": return sys.cwd
		"cat": return _cat(args)
		"chmod": return _chmod(args)
		"rm": return _rm(args)
		"sha256sum": return _sha(args)
		"sh", "bash":
			if args.is_empty():
				return ""
			return _exec(args[0], true)
		"./": return _exec(args[0], false)
	return ""


func _ls(args: PackedStringArray) -> String:
	var parsed := split_flags(args)
	var long: bool = "l" in parsed[0]
	var paths: PackedStringArray = parsed[1] if not parsed[1].is_empty() else PackedStringArray(["."])
	var out: PackedStringArray = []
	for p in paths:
		var path := sys.resolve(p)
		if sys.is_file(path):
			out.append(_ls_line(path, p) if long else p)
		elif sys.is_dir(path):
			if paths.size() > 1:
				out.append(p + ":")
			for entry in sys.list_dir(path):
				var full := path.trim_suffix("/") + "/" + entry.trim_suffix("/")
				out.append(_ls_line(full, entry.trim_suffix("/")) if long else entry)
		else:
			out.append("ls: cannot access '%s': No such file or directory" % p)
	return "\n".join(out)


func _ls_line(path: String, shown: String) -> String:
	if not sys.is_file(path):
		return "drwxr-xr-x 2 %s %s %5d Dec 18 09:00 %s" % [sys.scenario.user, sys.scenario.user, 4096, shown]
	var f: Dictionary = sys.files[path]
	var owner := "root" if path in sys.scenario.protected else sys.scenario.user
	return "-%s 1 %s %s %5s Dec 18 09:00 %s" % [VirtualSystem.mode_text(int(f.mode)), owner, owner,
		str(sys.size_of(path)), shown]


func _cd(args: PackedStringArray) -> String:
	var target := "~" if args.is_empty() else args[0]
	if target == "-":
		target = sys.previous_dir
	var path := sys.resolve(target)
	if sys.is_file(path):
		return "bash: cd: %s: Not a directory" % target
	if not sys.is_dir(path):
		return "bash: cd: %s: No such file or directory" % target
	sys.previous_dir = sys.cwd
	sys.cwd = path
	return ""


func _cat(args: PackedStringArray) -> String:
	if args.is_empty():
		return ""
	var out: PackedStringArray = []
	for a in args:
		var path := sys.resolve(a)
		if sys.is_file(path):
			out.append(String(sys.files[path].content).trim_suffix("\n"))
		elif sys.is_dir(path):
			out.append("cat: %s: Is a directory" % a)
		else:
			out.append("cat: %s: No such file or directory" % a)
	return "\n".join(out)


## +x, u+x, a+x, -x and octal (755, 644) modes.
func _chmod(args: PackedStringArray) -> String:
	if args.size() < 2:
		return "chmod: missing operand"
	var mode := args[0]
	var out: PackedStringArray = []
	for a in args.slice(1):
		var path := sys.resolve(a)
		if not sys.is_file(path):
			out.append("chmod: cannot access '%s': No such file or directory" % a)
			continue
		var current := int(sys.files[path].mode)
		var next := _apply_mode(mode, current)
		if next < 0:
			return "chmod: invalid mode: '%s'" % mode
		sys.files[path].mode = next
	return "\n".join(out)


static func _apply_mode(mode: String, current: int) -> int:
	if mode.length() == 3 and mode.is_valid_int():
		var n := 0
		for c in mode:
			if int(c) > 7:
				return -1
			n = n * 8 + int(c)
		return n
	var regex := RegEx.create_from_string("^([ugoa]*)([+-])([rwx]+)$")
	var m := regex.search(mode)
	if m == null:
		return -1
	var who := m.get_string(1) if m.get_string(1) != "" else "a"
	var bits := 0
	for c in m.get_string(3):
		bits |= {"r": 4, "w": 2, "x": 1}[c]
	var mask := 0
	if "u" in who or "a" in who:
		mask |= bits << 6
	if "g" in who or "a" in who:
		mask |= bits << 3
	if "o" in who or "a" in who:
		mask |= bits
	return current | mask if m.get_string(2) == "+" else current & ~mask


func _rm(args: PackedStringArray) -> String:
	var parsed := split_flags(args)
	var out: PackedStringArray = []
	for a: String in parsed[1]:
		var path := sys.resolve(a)
		if sys.is_file(path):
			out.append_array(_remove([path]))
		elif sys.is_dir(path) and ("r" in parsed[0] or "R" in parsed[0]):
			out.append_array(_remove(sys.files_under(path)))
		elif sys.is_dir(path):
			out.append("rm: cannot remove '%s': Is a directory" % a)
		else:
			out.append("rm: cannot remove '%s': No such file or directory" % a)
	return "\n".join(out)


## Deletes the files it may; a protected (root) file stays and gets rm's error.
func _remove(paths: PackedStringArray) -> PackedStringArray:
	var errors: PackedStringArray = []
	for path in paths:
		if path in sys.scenario.protected:
			errors.append("rm: cannot remove '%s': Permission denied" % path)
		else:
			sys.files.erase(path)
	return errors


func _sha(args: PackedStringArray) -> String:
	var out: PackedStringArray = []
	for a in args:
		var path := sys.resolve(a)
		if sys.is_file(path):
			out.append("%s  %s" % [String(sys.files[path].content).sha256_text(), a])
		else:
			out.append("sha256sum: %s: No such file or directory" % a)
	return "\n".join(out)


## "./x" needs the +x bit; "sh x" only needs the file.
func _exec(word: String, through_shell: bool) -> String:
	var path := sys.resolve(word)
	var shown := word
	if sys.is_dir(path) and not sys.is_file(path):
		return "bash: %s: Is a directory" % shown
	if not sys.is_file(path):
		return "bash: %s: No such file or directory" % shown
	if not through_shell and not sys.is_executable(path):
		return "bash: %s: Permission denied" % shown
	if not sys.scenario.scripts.has(path):
		return ""
	if path not in sys.ran:
		sys.ran.append(path)
	return String(sys.scenario.scripts[path])
