extends SceneTree
## Headless test for real Linux behind the terminal (x 19 Dec 2026, way a). Always: which
## scenarios a container can show, the setup script, the commit check line, the end marker.
## When Docker runs here: the Memory node really comes up in Alpine, `kill` alone does not
## stop the stubborn virusd, `kill -9` does, and `commit` on the shell screen verifies it.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_linux_backend.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

const MEMORY := "res://world/terminal/scenarios/memory.tres"
const UNIT_CHECKS := 6
const DOCKER_CHECKS := 6

var failures := 0
var checks := 0


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var memory: TerminalScenario = load(MEMORY)
	_test_units(memory)
	DockerLinux.enabled = true
	var expected := UNIT_CHECKS
	if DockerLinux.available():
		expected += DOCKER_CHECKS
		await _test_docker(memory)
		DockerLinux.down_all()
	else:
		print("SKIP  Docker is not running here: real-container checks skipped")
	_check("all %d checks ran (got %d)" % [expected, checks], checks == expected)
	print("RESULT: ", "OK" if failures == 0 else "%d FAILED" % failures)
	quit(1 if failures > 0 else 0)


func _test_units(memory: TerminalScenario) -> void:
	var network: TerminalScenario = load("res://world/terminal/scenarios/network.tres")
	var disk: SystemEvent = load("res://world/events/event_storage.tres")
	_check("Memory and Storage fit a container, Network (routes) and disk-full (sizes) do not",
		DockerLinux.can_run(memory) and DockerLinux.can_run(load(
		"res://world/terminal/scenarios/storage.tres")) and not DockerLinux.can_run(network)
		and not DockerLinux.can_run(disk.scenario))
	var setup := DockerLinux.setup_script(memory)
	_check("setup makes the user, writes README and starts virusd as repair",
		setup.contains("adduser -D -h '/home/repair' repair") and setup.contains("'/home/repair/README'")
		and setup.contains("su repair -c 'nohup /tmp/.cache/virusd"))
	_check("the stubborn virusd ignores SIGTERM", setup.contains("trap ") and setup.contains(" TERM"))
	var check := DockerLinux.check_line(memory, false)
	_check("commit checks the real process list",
		check.contains("! pgrep -f 'virusd'") and check.ends_with("echo \"__COMMIT__$__n\""))
	_check("the end marker gives status and folder",
		LinuxSession.parse_mark("__CW_END__1:/tmp") == {"status": 1, "cwd": "/tmp"}
		and LinuxSession.parse_mark("hello").is_empty())
	_check("setup's PID lines map fake to real", DockerLinux.parse_pids("x\n__PID__ 1337 42\n")
		== {"1337": "42"})


func _test_docker(memory: TerminalScenario) -> void:
	var screen := ShellScreen.new()
	screen.size = Vector2(900, 600)
	root.add_child(screen)
	screen.start(memory)
	_check("the screen connects to real Linux", screen.linux != null
		and screen.screen_lines()[-1].contains("real Linux"))
	var out := await _type(screen, "whoami; hostname; ps -o pid,user,args | grep [v]irusd")
	_check("it is the repair user on memory-node, virusd runs (%s)" % JSON.stringify(out),
		out.contains("repair") and out.contains("memory-node") and out.contains("virusd"))
	var real := String(DockerLinux.pids_for(memory).get("1337", ""))
	# Hints are locked behind the expert's clue cards (1a): hand them over first.
	for id in memory.clue_ids:
		ClueBook.add(StringName(id))
	_check("the hint names the real PID", real != ""
		and (await _type(screen, "hint; hint; hint")).contains("kill -9 " + real))
	await _type(screen, "kill " + real)
	_check("plain kill does not stop the stubborn one",
		(await _type(screen, "pgrep -f virusd")).contains(real))
	var done := [false]
	screen.committed.connect(func() -> void: done[0] = true)
	_check("commit before the fix is rejected",
		(await _type(screen, "commit")).contains("virusd is still running") and not done[0])
	await _type(screen, "kill -9 " + real)
	_check("after kill -9, commit verifies the repair",
		(await _type(screen, "commit")).contains("repair verified") and done[0])
	screen.queue_free()


## Types a line, waits for the real shell's answer, returns the new screen lines.
func _type(screen: ShellScreen, line: String) -> String:
	var before := screen.screen_lines().size()
	if line.begins_with("hint"):
		for part in line.split("; "):
			screen.type_text(part)
			screen.submit()
		return "\n".join(screen.screen_lines().slice(before))
	screen.type_text(line)
	screen.submit()
	for i in 200:
		await process_frame
		if not screen._busy:
			break
		OS.delay_msec(10)
	return "\n".join(screen.screen_lines().slice(before))


func _check(label: String, ok: bool) -> void:
	checks += 1
	if not ok:
		failures += 1
	print("PASS  " if ok else "FAIL  ", label)
