class_name DockerLinux
extends RefCounted
## Real Linux for a terminal through Docker (x 19 Dec 2026, way a): one small Alpine container
## per node, made from the TerminalScenario (its user, files, executables and fake processes),
## then a shell inside it as that user. --init reaps killed processes, so a kill -9 really
## ends one. The goal conditions become shell tests, so `commit` checks the real machine. The
## game falls back to the built-in shell when Docker is missing or a scenario uses things a
## container cannot show (routes, circuits, fake disk sizes).

const IMAGE := "alpine:3.20"
const PREFIX := "corrupted-"
## Goal kinds a container can check; a scenario with any other kind stays on the built-in shell.
const CHECKABLE: PackedStringArray = ["killed", "missing", "exec", "ran", "solved"]

## Off in headless runs (tests, tools) unless a test turns it on; CORRUPTED_LINUX=0 turns it off.
static var enabled: bool = DisplayServer.get_name() != "headless" \
	and OS.get_environment("CORRUPTED_LINUX") != "0"
## -1 unknown, 0 no, 1 yes: `docker info` is slow, so it runs once per game.
static var _available: int = -1
## Container name -> {fake pid (String): real pid (String)}.
static var _pids: Dictionary = {}


## Docker answers (the program exists and its daemon runs) and real Linux is on.
static func available() -> bool:
	if not enabled:
		return false
	if _available < 0:
		var out: Array = []
		_available = 1 if OS.execute(DockerSetup.docker(), ["info", "--format", "{{.ServerVersion}}"],
			out, true) == 0 else 0
	return _available == 1


## Asks Docker again next time (after the menu installed or started it).
static func forget() -> void:
	_available = -1
	DockerSetup._docker = ""


## Whether this scenario can run on a container: every goal is checkable and it needs no
## routes, circuits or fake sizes.
static func can_run(scenario: TerminalScenario) -> bool:
	if not scenario.routes.is_empty() or not scenario.sizes.is_empty():
		return false
	if not scenario.databases.is_empty():
		return false
	for goal in scenario.goal:
		if goal.get_slice(":", 0) not in CHECKABLE:
			return false
	return true


static func container(scenario: TerminalScenario) -> String:
	return PREFIX + String(scenario.hostname).to_lower().replace(" ", "-")


## Starts the scenario's container (once per game; this game's running one is kept, so work
## survives walking away; one left by an earlier game is rebuilt) and builds it. Returns ""
## or the error text.
static func up(scenario: TerminalScenario) -> String:
	var name := container(scenario)
	var out: Array = []
	if _pids.has(name) and OS.execute(DockerSetup.docker(), ["inspect", "-f", "{{.State.Running}}", name],
			out, true) == 0 and str(out[0]).strip_edges() == "true":
		return ""
	OS.execute(DockerSetup.docker(), ["rm", "-f", name], [], true)
	out.clear()
	if OS.execute(DockerSetup.docker(), ["run", "-d", "--rm", "--init", "--name", name, "--hostname",
			scenario.hostname, IMAGE, "sleep", "infinity"], out, true) != 0:
		return "docker run failed: %s" % str(out[0]).strip_edges()
	out.clear()
	# Base64: OS.execute mangles quotes inside an argument, so the script travels as letters.
	var packed := Marshalls.utf8_to_base64(setup_script(scenario))
	if OS.execute(DockerSetup.docker(), ["exec", name, "sh", "-c", "echo %s | base64 -d | sh" % packed], out,
			true) != 0:
		return "setup failed: %s" % str(out[0]).strip_edges()
	_pids[name] = parse_pids(str(out[0]))
	var root := (Engine.get_main_loop() as SceneTree).root
	if not root.tree_exiting.is_connected(down_all):
		root.tree_exiting.connect(down_all)
	return ""


## The program and arguments for a shell inside the container as the scenario's user.
static func shell_command(scenario: TerminalScenario) -> Array:
	return [DockerSetup.docker(), PackedStringArray(["exec", "-i", "-u", scenario.user, "-w", scenario.home,
		"-e", "HOME=" + scenario.home, "-e", "USER=" + scenario.user, container(scenario),
		"sh"])]


## Removes every game container (the game calls this when it quits).
static func down_all() -> void:
	if _pids.is_empty():
		return
	var out: Array = []
	OS.execute(DockerSetup.docker(), ["ps", "-aq", "--filter", "name=" + PREFIX], out, true)
	for id in str(out[0]).split("\n", false):
		OS.execute(DockerSetup.docker(), ["rm", "-f", id], [], true)
	_pids.clear()


## Real PIDs for the scenario's fake ones, to correct the hints ("kill -9 1337").
static func pids_for(scenario: TerminalScenario) -> Dictionary:
	return _pids.get(container(scenario), {})


## The root script that builds the node: the user, the files with their modes and owners,
## scripts that leave a "ran" mark and print their scripted output, the fake processes (a
## looping script at the process's path, run as its user; stubborn ones ignore SIGTERM),
## and one "__PID__ fake real" line per process.
static func setup_script(scenario: TerminalScenario) -> String:
	var user := scenario.user
	var lines: PackedStringArray = ["set -e", "adduser -D -h %s %s >/dev/null 2>&1 || true"
		% [_q(scenario.home), user], "mkdir -p %s" % _q(scenario.home)]
	for path: String in scenario.files:
		var text := String(scenario.files[path])
		if scenario.scripts.has(path):
			text = _script_text(path, String(scenario.scripts[path]))
		var mode := "755" if path in scenario.executables else "644"
		lines.append("mkdir -p %s" % _q(path.get_base_dir()))
		lines.append("printf '%%s' %s > %s" % [_q(text), _q(path)])
		lines.append("chmod %s %s" % [mode, _q(path)])
		var owner := "root" if path in scenario.protected else user
		lines.append("chown %s:%s %s" % [owner, owner, _q(path)])
	lines.append("chown %s:%s %s" % [user, user, _q(scenario.home)])
	for p: Dictionary in scenario.processes:
		var cmd := String(p.cmd)
		if String(p.get("user", "")) == "root" or not cmd.begins_with("/") \
				or cmd.begins_with("/usr/bin/") or cmd.begins_with("/bin/"):
			continue
		var trap := "trap '' TERM\n" if cmd.get_file() in scenario.stubborn else ""
		lines.append("mkdir -p %s" % _q(cmd.get_base_dir()))
		lines.append("printf '%%s' %s > %s" % [_q("#!/bin/sh\n%swhile :; do sleep 5; done\n"
			% trap), _q(cmd)])
		lines.append("chmod 755 %s; chown %s:%s %s" % [_q(cmd), user, user, _q(cmd)])
		lines.append("chown %s:%s %s" % [user, user, _q(cmd.get_base_dir())])
		lines.append("su %s -c %s" % [user, _q("nohup %s >/dev/null 2>&1 &" % cmd)])
		lines.append("sleep 0.2; echo \"__PID__ %d $(pgrep -f %s | head -1)\""
			% [int(p.pid), _q("^/bin/sh " + cmd)])
	return "\n".join(lines)


## A fake repair script: prints its scripted output and leaves the "ran" mark.
static func _script_text(path: String, output: String) -> String:
	var body := "#!/bin/sh\n"
	for line in output.split("\n"):
		body += "echo %s\n" % _q(line)
	return body + "touch %s\n" % _q(ran_mark(path))


static func ran_mark(path: String) -> String:
	return "/tmp/.ran" + path.replace("/", "_")


## One shell line that prints "__COMMIT__<n>" with n failed goals, and a "__GOAL__ text" line
## for each one, so commit can say what is left like the built-in shell does.
static func check_line(scenario: TerminalScenario, circuit_solved: bool) -> String:
	var parts: PackedStringArray = ["__n=0"]
	for goal in scenario.goal:
		var kind := goal.get_slice(":", 0)
		var what := goal.substr(kind.length() + 1)
		var test := ""
		var left := ""
		match kind:
			"killed":
				test = "! pgrep -f %s >/dev/null" % _q(what)
				left = "%s is still running" % what
			"missing":
				test = "[ ! -e %s ]" % _q(what)
				left = "%s still exists" % what.get_file()
			"exec":
				test = "[ -x %s ]" % _q(what)
				left = "%s is not executable" % what.get_file()
			"ran":
				test = "[ -e %s ]" % _q(ran_mark(what))
				left = "%s has not run" % what.get_file()
			"solved":
				test = "true" if circuit_solved else "false"
				left = "the circuit is not solved"
		parts.append("%s || { __n=$((__n+1)); echo %s; }" % [test, _q("__GOAL__ " + left)])
	parts.append("echo \"__COMMIT__$__n\"")
	return "; ".join(parts)


## {fake: real} from the setup's "__PID__ fake real" lines.
static func parse_pids(text: String) -> Dictionary:
	var out := {}
	for line in text.split("\n"):
		if line.begins_with("__PID__ "):
			var parts := line.split(" ", false)
			if parts.size() >= 3:
				out[parts[1]] = parts[2]
	return out


## Single-quoted for sh (a ' inside becomes '\'').
static func _q(text: String) -> String:
	return "'" + text.replace("'", "'\\''") + "'"
