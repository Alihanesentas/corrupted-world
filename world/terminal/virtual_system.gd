class_name VirtualSystem
extends RefCounted
## The state a terminal's commands read and change (12.1): files with their modes, the
## working folder, processes and routes. Built from a TerminalScenario; the goal is checked
## against this state, so any order of commands that gets there counts (C2).

const MODE_FILE := 420  # 0644
const MODE_EXEC := 493  # 0755
## Folders every node has, even with nothing in them (the Linux layout the player expects).
const ROOT_DIRS: PackedStringArray = ["/bin", "/dev", "/etc", "/home", "/proc", "/tmp", "/usr",
	"/usr/bin", "/var"]
## Files under these belong to root: `ls -l` shows root, `rm` and `>` are refused.
const SYSTEM_PREFIXES: PackedStringArray = ["/bin/", "/dev/", "/etc/", "/proc/", "/usr/"]
## Total memory /proc/meminfo reports, in kB (4 GiB).
const MEM_TOTAL_KB := 4194304

var scenario: TerminalScenario
var cwd: String
var previous_dir: String
## Absolute path -> {"content": String, "mode": int}.
var files: Dictionary = {}
var processes: Array[Dictionary] = []
## {"net": String (a.b.c.d/bits or "default"), "via": String}.
var routes: Array[Dictionary] = []
## Folders that exist even when empty (`mkdir`, the standard layout).
var dirs: PackedStringArray = []
## Scripts that ran to the end.
var ran: PackedStringArray = []
## The scenario's circuit passed its test on the circuit panel ("solved:circuit").
var circuit_solved: bool = false


func _init(from: TerminalScenario) -> void:
	scenario = from
	cwd = from.home
	previous_dir = from.home
	for path: String in from.files:
		var mode := MODE_EXEC if path in from.executables else MODE_FILE
		files[path] = {"content": String(from.files[path]), "mode": mode}
	for p: Dictionary in from.processes:
		processes.append(p.duplicate())
	for line in from.routes:
		var r := parse_route(line)
		if not r.is_empty():
			routes.append(r)
	dirs = ROOT_DIRS.duplicate()
	dirs.append(from.home)
	_add_system_file("/etc/hostname", from.hostname + "\n")
	_add_system_file("/etc/os-release", "NAME=\"Corrupted Linux\"\nVERSION=\"6.6 (System of a Down)\"\n"
		+ "ID=corrupted\nPRETTY_NAME=\"Corrupted Linux 6.6\"\n")
	_add_system_file("/etc/passwd", "root:x:0:0:root:/root:/bin/bash\n%s:x:1000:1000::%s:/bin/bash\n"
		% [from.user, from.home])
	var hosts := "127.0.0.1\tlocalhost\n"
	for host: String in from.hosts:
		hosts += "%s\t%s\n" % [from.hosts[host], host]
	_add_system_file("/etc/hosts", hosts)
	refresh_proc()


## Puts the command names in /usr/bin (and the shells in /bin), so `ls /usr/bin` and
## `which` show what the node can run.
func install_commands(names: PackedStringArray) -> void:
	for name in names:
		_add_system_file("/usr/bin/" + name, "\u007fELF (binary)\n", MODE_EXEC)
	for shell_name in ["bash", "sh"]:
		_add_system_file("/bin/" + shell_name, "\u007fELF (binary)\n", MODE_EXEC)


## Rebuilds /proc from the process list: one folder per PID with status and cmdline, plus
## meminfo and uptime. Called before each command, so a killed process is gone from it.
func refresh_proc() -> void:
	for path: String in files.keys():
		if path.begins_with("/proc/"):
			files.erase(path)
	var used := 0.0
	for p in processes:
		var pid := int(p.pid)
		var kb := int(float(p.get("mem", 0.0)) / 100.0 * MEM_TOTAL_KB)
		used += kb
		_add_system_file("/proc/%d/cmdline" % pid, String(p.cmd) + "\n")
		_add_system_file("/proc/%d/status" % pid, "Name:\t%s\nState:\tS (sleeping)\nPid:\t%d\n"
			% [String(p.cmd).get_file(), pid] + "Uid:\t%s\nVmRSS:\t%d kB\n"
			% [("0" if String(p.get("user", "")) == "root" else "1000"), kb])
	_add_system_file("/proc/meminfo", "MemTotal:  %8d kB\nMemFree:   %8d kB\n"
		% [MEM_TOTAL_KB, maxi(0, MEM_TOTAL_KB - int(used))])
	_add_system_file("/proc/uptime", "86412.07 170233.51\n")


func _add_system_file(path: String, content: String, mode: int = MODE_FILE) -> void:
	if not files.has(path):
		files[path] = {"content": content, "mode": mode}


## Root's files: the standard system folders and the scenario's `protected` list.
func is_root_owned(path: String) -> bool:
	if path in scenario.protected:
		return true
	for prefix in SYSTEM_PREFIXES:
		if path.begins_with(prefix):
			return true
	return false


# --- Paths and files ---------------------------------------------------------------------

## Absolute, clean form of `path` seen from the working folder ("~" is home).
func resolve(path: String) -> String:
	if path == "" or path == "~":
		return scenario.home
	if path.begins_with("~/"):
		path = scenario.home + path.substr(1)
	elif not path.begins_with("/"):
		path = cwd.trim_suffix("/") + "/" + path
	var parts: PackedStringArray = []
	for part in path.split("/", false):
		if part == "..":
			if not parts.is_empty():
				parts.remove_at(parts.size() - 1)
		elif part != ".":
			parts.append(part)
	return "/" + "/".join(parts)


func is_file(path: String) -> bool:
	return files.has(path)


## A folder exists when some file lives under it (the root always does).
## Size in bytes: the scenario's `sizes` entry, else the length of the text (12.16).
func size_of(path: String) -> int:
	if scenario.sizes.has(path):
		return int(scenario.sizes[path])
	return String(files[path].content).to_utf8_buffer().size() if files.has(path) else 0


## Every file inside the folder `dir`, at any depth, sorted.
func files_under(dir: String) -> PackedStringArray:
	var prefix := dir.trim_suffix("/") + "/"
	var out: PackedStringArray = []
	for path: String in files:
		if path.begins_with(prefix):
			out.append(path)
	out.sort()
	return out


## Bytes the files take on the disk together (`df`).
func used_bytes() -> int:
	var total := 0
	for path: String in files:
		total += size_of(path)
	return total


## du -h style: 512, 4.0K, 1.5M, 3.2G (1K = 1024 bytes).
static func human_size(bytes: int) -> String:
	if bytes < 1024:
		return str(bytes)
	var value := float(bytes)
	for unit in ["K", "M", "G", "T"]:
		value /= 1024.0
		if value < 1024.0 or unit == "T":
			return ("%.1f%s" % [value, unit]) if value < 10.0 else ("%d%s" % [ceili(value), unit])
	return str(bytes)


func is_dir(path: String) -> bool:
	if path == "/" or path in dirs:
		return true
	var prefix := path.trim_suffix("/") + "/"
	for f: String in files:
		if f.begins_with(prefix):
			return true
	return false


## Names directly inside a folder, folders first marked with a trailing "/".
func list_dir(path: String) -> PackedStringArray:
	var prefix := "/" if path == "/" else path + "/"
	var folders: PackedStringArray = []
	var plain: PackedStringArray = []
	for f: String in files:
		if not f.begins_with(prefix):
			continue
		var rest := f.substr(prefix.length())
		var slash := rest.find("/")
		if slash >= 0:
			var d := rest.substr(0, slash) + "/"
			if d not in folders:
				folders.append(d)
		else:
			plain.append(rest)
	for d in dirs:
		if d.begins_with(prefix) and not d.substr(prefix.length()).contains("/"):
			var shown := d.substr(prefix.length()) + "/"
			if shown not in folders:
				folders.append(shown)
	folders.sort()
	plain.sort()
	return folders + plain


func is_executable(path: String) -> bool:
	return is_file(path) and (int(files[path].mode) & 64)  # owner x (0100) != 0


## "rwxr-xr-x" for a mode.
static func mode_text(mode: int) -> String:
	var out := ""
	for shift: int in [6, 3, 0]:
		var bits := (mode >> shift) & 7
		out += ("r" if bits & 4 else "-") + ("w" if bits & 2 else "-") + ("x" if bits & 1 else "-")
	return out


# --- Processes -----------------------------------------------------------------------------

func find_pid(pid: int) -> Dictionary:
	for p in processes:
		if int(p.pid) == pid:
			return p
	return {}


func has_process(cmd: String) -> bool:
	for p in processes:
		if String(p.cmd) == cmd or String(p.cmd).get_file() == cmd:
			return true
	return false


# --- Network -------------------------------------------------------------------------------

## "10.0.3.0/24 via 10.0.0.9" or "default via 10.0.0.1" -> {"net", "via"}; {} if malformed.
static func parse_route(line: String) -> Dictionary:
	var words := line.split(" ", false)
	if words.size() != 3 or words[1] != "via":
		return {}
	return {"net": words[0], "via": words[2]}


## The IP for a host name or an address; "" for an unknown name.
func ip_of(host: String) -> String:
	if scenario.hosts.has(host):
		return String(scenario.hosts[host])
	return host if host.is_valid_ip_address() else ""

## The route traffic to `ip` takes: the longest matching net, then "default"; among equal
## matches the newest route wins (a route added to fix a dead one takes over). {} if none.
## The route traffic to `ip` takes: the longest matching net, then "default". {} if none.
func route_for(ip: String) -> Dictionary:
	var best: Dictionary = {}
	var best_bits := -1
	for r in routes:
		var bits := 0 if r.net == "default" else in_net(ip, r.net)
		if bits >= 0 and bits >= best_bits:
			best = r
			best_bits = bits
	return best


## The prefix length when `ip` is inside `net` (a.b.c.d/bits), else -1.
static func in_net(ip: String, net: String) -> int:
	var parts := net.split("/")
	if parts.size() != 2 or not parts[0].is_valid_ip_address() or not ip.is_valid_ip_address():
		return -1
	var bits := clampi(int(parts[1]), 0, 32)
	var mask := 0 if bits == 0 else (0xFFFFFFFF << (32 - bits)) & 0xFFFFFFFF
	return bits if (_ip_int(ip) & mask) == (_ip_int(parts[0]) & mask) else -1


static func _ip_int(ip: String) -> int:
	var n := 0
	for part in ip.split("."):
		n = (n << 8) | (int(part) & 255)
	return n


## True when the route to `ip` goes through a live gateway that forwards to it.
func reachable(ip: String) -> bool:
	var r := route_for(ip)
	if r.is_empty() or not scenario.live_gateways.has(r.via):
		return false
	var nets: Array = scenario.live_gateways[r.via]
	if nets.is_empty():
		return true
	for net: String in nets:
		if in_net(ip, net) >= 0:
			return true
	return false
