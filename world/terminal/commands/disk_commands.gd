extends TerminalCommands
## Disk space (12.16, the "disk full" system event): du shows what takes the space, folder
## by folder; df shows how full the disk is. Sizes come from VirtualSystem.size_of, so a
## scenario can give a dump file gigabytes without holding the text.


func handles() -> PackedStringArray:
	return ["du", "df"]


func run(name: String, args: PackedStringArray) -> String:
	match name:
		"du": return _du(args)
		"df": return _df(args)
	return ""


## du [-h] [-s] [-a] [path...]: each folder's total, deepest first and the asked folder last
## (-s: only that total, -a: files too). Without -h the numbers are KiB, as the real tool.
func _du(args: PackedStringArray) -> String:
	var parsed := split_flags(args)
	var flags: String = parsed[0]
	var paths: PackedStringArray = parsed[1] if not parsed[1].is_empty() else PackedStringArray(["."])
	var out: PackedStringArray = []
	for p in paths:
		var path := sys.resolve(p)
		if sys.is_file(path):
			out.append(_du_line(_kib(sys.size_of(path)), p, flags))
		elif not sys.is_dir(path):
			out.append("du: cannot access '%s': No such file or directory" % p)
		elif "s" in flags:
			out.append(_du_line(_dir_kib(path), p, flags))
		else:
			out.append_array(_du_tree(path, p, flags))
	return "\n".join(out)


## The folder's lines in du order: every subfolder (and file with -a) before its parent.
func _du_tree(path: String, shown: String, flags: String) -> PackedStringArray:
	var out: PackedStringArray = []
	for entry in sys.list_dir(path):
		var full := path.trim_suffix("/") + "/" + entry.trim_suffix("/")
		var name := shown.trim_suffix("/") + "/" + entry.trim_suffix("/")
		if sys.is_file(full):
			if "a" in flags:
				out.append(_du_line(_kib(sys.size_of(full)), name, flags))
		else:
			out.append_array(_du_tree(full, name, flags))
	out.append(_du_line(_dir_kib(path), shown, flags))
	return out


func _dir_kib(path: String) -> int:
	var total := 0
	for file in sys.files_under(path):
		total += _kib(sys.size_of(file))
	return total


func _du_line(kib: int, shown: String, flags: String) -> String:
	var size := VirtualSystem.human_size(kib * 1024) if "h" in flags else str(kib)
	return "%s\t%s" % [size, shown]


## Whole KiB, rounded up: a 1-byte file still takes a block.
static func _kib(bytes: int) -> int:
	return ceili(bytes / 1024.0)


## df [-h]: one disk, mounted on /.
func _df(args: PackedStringArray) -> String:
	var total := sys.scenario.disk_size
	if total <= 0:
		return "df: no file systems processed"
	var used := mini(sys.used_bytes(), total)
	var human: bool = "h" in split_flags(args)[0]
	var percent := ceili(100.0 * used / total)
	if human:
		return "Filesystem      Size  Used Avail Use%% Mounted on\n/dev/sda1  %8s %5s %5s %3d%% /" \
			% [VirtualSystem.human_size(total), VirtualSystem.human_size(used),
			VirtualSystem.human_size(total - used), percent]
	return "Filesystem     1K-blocks     Used Available Use% Mounted on\n" \
		+ ("/dev/sda1      %9d %8d %9d %3d%% /" % [total / 1024, used / 1024,
		(total - used) / 1024, percent])
