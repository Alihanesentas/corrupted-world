extends TerminalCommands
## Processes (12.6): ps, top, kill (-9, -KILL, -SIGKILL, -s KILL), pkill and killall.

const SIGNALS := {"9": 9, "KILL": 9, "SIGKILL": 9, "15": 15, "TERM": 15, "SIGTERM": 15}
const USAGE := "kill: usage: kill [-s sigspec | -n signum | -sigspec] pid | jobspec ... or kill -l [sigspec]"


func handles() -> PackedStringArray:
	return ["ps", "top", "kill", "pkill", "killall"]


func run(name: String, args: PackedStringArray) -> String:
	match name:
		"ps": return _ps(args)
		"top": return _top()
		"kill": return _kill(args)
		"pkill", "killall": return _kill_by_name(name, args)
	return ""


## Plain `ps` shows this terminal's own shell; `ps aux`, `ps -e`, `ps -ef`, `ps -A` show all.
func _ps(args: PackedStringArray) -> String:
	var all := false
	for a in args:
		if a in ["aux", "-aux", "ax", "-e", "-ef", "-A", "-eF", "auxf"]:
			all = true
	if not all:
		return "    PID TTY          TIME CMD\n   %d pts/0    00:00:00 bash\n   %d pts/0    00:00:00 ps" % [900, 901]
	var lines: PackedStringArray = ["USER         PID %CPU %MEM COMMAND"]
	for p in sys.processes:
		lines.append("%-10s %5d %4.1f %4.1f %s" % [p.user, int(p.pid), float(p.cpu), float(p.mem), p.cmd])
	return "\n".join(lines)


## One snapshot, busiest first.
func _top() -> String:
	var list := sys.processes.duplicate()
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.cpu) > float(b.cpu))
	var cpu := 0.0
	for p in list:
		cpu += float(p.cpu)
	var lines: PackedStringArray = ["Tasks: %d total   %%Cpu(s): %.1f us" % [list.size(), minf(cpu, 100.0)],
		"    PID USER      %CPU %MEM COMMAND"]
	for p in list:
		lines.append("%7d %-9s %4.1f %4.1f %s" % [int(p.pid), p.user, float(p.cpu), float(p.mem), p.cmd])
	return "\n".join(lines)


func _kill(args: PackedStringArray) -> String:
	var signal_no := 15
	var pids: PackedStringArray = []
	var i := 0
	while i < args.size():
		var a := args[i]
		if a == "-l":
			return " 9) SIGKILL\t15) SIGTERM"
		if a == "-s" or a == "-n":
			i += 1
			if i >= args.size() or not SIGNALS.has(args[i].to_upper()):
				return "bash: kill: %s: invalid signal specification" % (args[i] if i < args.size() else "")
			signal_no = SIGNALS[args[i].to_upper()]
		elif a.begins_with("-"):
			var spec := a.substr(1).to_upper()
			if not SIGNALS.has(spec):
				return "bash: kill: %s: invalid signal specification" % a.substr(1)
			signal_no = SIGNALS[spec]
		else:
			pids.append(a)
		i += 1
	if pids.is_empty():
		return USAGE
	var out: PackedStringArray = []
	for word in pids:
		if not word.is_valid_int():
			out.append("bash: kill: %s: arguments must be process or job IDs" % word)
			continue
		var p := sys.find_pid(int(word))
		if p.is_empty():
			out.append("bash: kill: (%s) - No such process" % word)
		elif String(p.user) == "root" and sys.scenario.user != "root":
			out.append("bash: kill: (%s) - Operation not permitted" % word)
		else:
			_signal(p, signal_no)
	return "\n".join(out)


func _kill_by_name(name: String, args: PackedStringArray) -> String:
	var signal_no := 15
	var names: PackedStringArray = []
	for a in args:
		if a.begins_with("-"):
			signal_no = SIGNALS.get(a.substr(1).to_upper(), signal_no)
		else:
			names.append(a)
	if names.is_empty():
		return "%s: no process name specified" % name if name == "killall" else "pkill: no matching criteria specified"
	var target: String = names[0]
	var hit := false
	for p in sys.processes.duplicate():
		if String(p.cmd).get_file().begins_with(target) and String(p.user) != "root":
			_signal(p, signal_no)
			hit = true
	if not hit and name == "killall":
		return "%s: no process found" % target
	return ""


## SIGKILL always ends a process; SIGTERM ends it unless the scenario marks it stubborn.
func _signal(p: Dictionary, signal_no: int) -> void:
	var stubborn := String(p.cmd).get_file() in sys.scenario.stubborn or String(p.cmd) in sys.scenario.stubborn
	if signal_no == 9 or not stubborn:
		sys.processes.erase(p)
