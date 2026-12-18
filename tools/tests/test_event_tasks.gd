extends SceneTree
## Headless test for the system events' shell tasks (12.16) and the disk commands they need:
## df -h shows the full disk, du -h finds the folder that takes it, rm -r frees it, and
## root's records survive a careless rm -r (Permission denied). The memory leak and the packet loss
## tasks are solved with real commands; a half fix says what is left.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_event_tasks.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

const EXPECTED_CHECKS := 12

var failures := 0
var checks := 0


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	_test_disk()
	_test_records_kept()
	_test_memory()
	_test_network()
	_check("all %d checks ran (got %d)" % [EXPECTED_CHECKS, checks], checks == EXPECTED_CHECKS)
	print("RESULT: ", "OK" if failures == 0 else "%d FAILED" % failures)
	quit(1 if failures > 0 else 0)


func _shell(region: String) -> Shell:
	var event: SystemEvent = load("res://world/events/event_%s.tres" % region)
	return Shell.new(event.scenario)


func _test_disk() -> void:
	var sh := _shell("storage")
	_check("df -h: 8.0G disk at 99%", sh.run("df -h").contains("8.0G") and sh.run("df -h").contains("99%"))
	var du := sh.run("du -h /var")
	var lines := du.split("\n")
	_check("du -h /var: /var/tmp/.cache listed, folders before /var, /var last",
		du.contains("/var/tmp/.cache") and lines[-1].ends_with("\t/var")
		and lines[-1].begins_with("7.9G"))
	_check("du -sh: only the total", sh.run("du -sh /var/tmp/.cache").split("\n").size() == 1)
	_check("commit before the fix names what is left", sh.run("commit").contains("core.dump still exists"))
	sh.run("rm -r /var/tmp/.cache")
	_check("rm -r frees the disk", sh.run("df -h").contains(" 19%") and not sh.sys.is_dir("/var/tmp/.cache"))
	var done := [false]
	sh.committed.connect(func() -> void: done[0] = true)
	sh.run("commit")
	_check("commit finishes the disk-full task", done[0])


func _test_records_kept() -> void:
	var sh := _shell("storage")
	var out := sh.run("rm -r /var")
	_check("rm -r /var: root's records stay (Permission denied), the virus files go",
		out.contains("records.db': Permission denied") and sh.sys.is_file("/var/lib/db/records.db")
		and not sh.sys.is_file("/var/tmp/.cache/core.dump"))


func _test_memory() -> void:
	var sh := _shell("memory")
	var top := sh.run("top").split("\n")
	_check("top shows leakd at the top", "\n".join(top.slice(0, 9)).contains("leakd"))
	sh.run("kill 2716")
	var done := [false]
	sh.committed.connect(func() -> void: done[0] = true)
	sh.run("commit")
	_check("kill 2716 + commit ends the memory leak", done[0])


func _test_network() -> void:
	var sh := _shell("network")
	_check("ping mirror fails, ping core works",
		not sh.sys.reachable(sh.sys.ip_of("mirror")) and sh.sys.reachable(sh.sys.ip_of("core")))
	sh.run("route del default")
	sh.run("route add default gw 10.0.0.1")
	_check("a working default route reaches the mirror", sh.sys.reachable(sh.sys.ip_of("mirror")))
	var done := [false]
	sh.committed.connect(func() -> void: done[0] = true)
	sh.run("commit")
	_check("commit ends the packet loss", done[0])


func _check(label: String, ok: bool) -> void:
	checks += 1
	if not ok:
		failures += 1
	print(("PASS  " if ok else "FAIL  ") + label)
