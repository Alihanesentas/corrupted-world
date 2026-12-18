extends SceneTree
## Headless test for the fake shell (12.1, x 18 Dec 2026): files, permissions, processes,
## routes, pipes, the goal check behind `commit` (C2), the real-world spellings and error
## messages (C3), Tab completion, history and hints.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_shell.gd

const EXPECTED_CHECKS := 53

var checks := 0
var failures := 0


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	_test_files()
	_test_processes()
	_test_network()
	_test_shell_features()
	_test_goal()
	_check(checks + 1 == EXPECTED_CHECKS, "all %d checks ran (got %d)" % [EXPECTED_CHECKS, checks + 1])
	print("shell: %d checks, %d failed" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _check(ok: bool, what: String) -> void:
	checks += 1
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		failures += 1


func _scenario() -> TerminalScenario:
	var s := TerminalScenario.new()
	s.hostname = "memory-node"
	s.user = "repair"
	s.home = "/home/repair"
	s.files = {"/home/repair/notes.txt": "the virus hides in memory\nkill it with signal 9\n",
		"/home/repair/repair.sh": "#!/bin/sh\nrestore --all\n",
		"/home/repair/logs/boot.log": "ok\nvirus.exe started\nok\n",
		"/etc/hosts": "10.0.3.7 core\n"}
	s.scripts = {"/home/repair/repair.sh": "restoring... done"}
	s.processes = [{"pid": 1, "user": "root", "cpu": 0.1, "mem": 0.2, "cmd": "/sbin/init"},
		{"pid": 42, "user": "repair", "cpu": 97.0, "mem": 12.0, "cmd": "/tmp/virus.exe"},
		{"pid": 77, "user": "repair", "cpu": 1.0, "mem": 0.5, "cmd": "worm"}]
	s.stubborn = PackedStringArray(["virus.exe"])
	s.hosts = {"core": "10.0.3.7"}
	s.routes = PackedStringArray(["default via 10.0.0.1"])
	# The local gateway only knows the near nets; 10.0.0.9 reaches everything.
	s.live_gateways = {"10.0.0.1": ["10.0.0.0/23", "10.0.2.0/24"], "10.0.0.9": []}
	s.hops = {"10.0.3.7": ["10.0.0.1 gw", "10.0.2.1 switch", "10.0.3.7 core"]}
	s.goal = PackedStringArray(["killed:virus.exe", "reachable:core", "ran:/home/repair/repair.sh"])
	s.hints = PackedStringArray(["look at the processes", "kill -9 the virus"])
	return s


func _test_files() -> void:
	var sh := Shell.new(_scenario())
	_check(sh.run("ls") == "logs/\nnotes.txt\nrepair.sh", "ls lists folders first, then files")
	_check(sh.run("ls -l").contains("-rw-r--r-- 1 repair repair") and sh.run("ls -la").contains("drwxr-xr-x"),
		"ls -l and ls -la show permissions")
	_check(sh.run("cat nope") == "cat: nope: No such file or directory", "cat on a missing file errors like cat")
	_check(sh.run("cat logs") == "cat: logs: Is a directory", "cat on a folder errors like cat")
	sh.run("cd logs")
	_check(sh.run("pwd") == "/home/repair/logs" and sh.prompt() == "repair@memory-node:~/logs$ ", "cd and the prompt")
	sh.run("cd ..")
	_check(sh.run("cd notes.txt") == "bash: cd: notes.txt: Not a directory", "cd into a file errors like bash")
	_check(sh.run("cat /etc/hosts") == "10.0.3.7 core", "cat an absolute path")
	_check(sh.run("./repair.sh") == "bash: ./repair.sh: Permission denied", "a script without +x is refused")
	_check(sh.run("chmod 999 repair.sh") == "chmod: invalid mode: '999'", "a bad octal mode errors like chmod")
	sh.run("chmod u+x repair.sh")
	_check(sh.run("ls -l repair.sh").begins_with("-rwxr--r--"), "chmod u+x sets only the owner's x")
	_check(sh.run("./repair.sh") == "restoring... done", "./repair.sh runs once executable")
	var sh2 := Shell.new(_scenario())
	_check(sh2.run("sh repair.sh") == "restoring... done", "sh repair.sh runs without +x")
	_check(sh.run("sha256sum notes.txt").begins_with(
		"the virus hides in memory\nkill it with signal 9\n".sha256_text() + "  notes.txt"), "sha256sum prints hash and name")
	sh.run("rm logs/boot.log")
	_check(not sh.sys.is_dir("/home/repair/logs"), "rm removes a file (an empty folder is gone)")


func _test_processes() -> void:
	var sh := Shell.new(_scenario())
	_check(not sh.run("ps").contains("virus") and sh.run("ps aux").contains("/tmp/virus.exe"),
		"ps shows only this shell, ps aux shows everything")
	_check(sh.run("top").split("\n")[2].contains("virus.exe"), "top puts the busiest process first")
	_check(sh.run("kill 42") == "" and sh.sys.has_process("virus.exe"), "SIGTERM does not stop a stubborn process")
	_check(sh.run("kill 99") == "bash: kill: (99) - No such process", "kill on a missing PID errors like bash")
	_check(sh.run("kill abc") == "bash: kill: abc: arguments must be process or job IDs", "kill on a word errors")
	_check(sh.run("kill -9 1") == "bash: kill: (1) - Operation not permitted", "root's processes are protected")
	_check(sh.run("kill") == ProcessCommandsTestShim.USAGE, "kill alone prints usage")
	for spelling in ["kill -9 42", "kill -KILL 42", "kill -SIGKILL 42", "kill -s KILL 42"]:
		var each := Shell.new(_scenario())
		each.run(spelling)
		_check(not each.sys.has_process("virus.exe"), "'%s' stops the process" % spelling)
	sh.run("killall worm")
	_check(not sh.sys.has_process("worm"), "killall stops by name")
	_check(sh.run("killall ghost") == "ghost: no process found", "killall on a missing name errors")


func _test_network() -> void:
	var sh := Shell.new(_scenario())
	_check(sh.run("ping nohost") == "ping: nohost: Name or service not known", "ping on an unknown name")
	var no_route := Shell.new(_scenario())
	no_route.run("ip route del default")
	_check(no_route.run("ping core") == "ping: connect: Network is unreachable", "ping without any route")
	sh.run("route del default")
	sh.run("route add default gw 10.0.0.5")
	_check(sh.run("ping -c 2 core").contains("Destination Host Unreachable") and sh.run("ping core").contains("100% packet loss"),
		"ping through a dead gateway loses every packet")
	var trace := Shell.new(_scenario())
	var lines := trace.run("traceroute core").split("\n")
	_check(lines[2].contains("switch (10.0.2.1)") and lines[3].contains("* * *")
		and trace.run("ping core").contains("From 10.0.0.1"), "traceroute shows where the path breaks")
	trace.run("route del -net 10.0.3.0/24")
	trace.run("route add -net 10.0.3.0 netmask 255.255.255.0 gw 10.0.0.9")
	_check(trace.run("ping core").contains("0% packet loss") and trace.run("traceroute core").contains("core (10.0.3.7)"),
		"route add with netmask fixes ping and traceroute")
	_check(trace.run("route add -net 10.0.3.0/24 gw 10.0.0.9") == "SIOCADDRT: File exists", "a route twice errors")
	var ip := Shell.new(_scenario())
	ip.run("ip route add 10.0.3.0/24 via 10.0.0.9")
	_check(ip.sys.reachable("10.0.3.7") and ip.run("ip route").contains("10.0.3.0/24 via 10.0.0.9"), "ip route add works too")
	_check(ip.run("route -n").contains("255.255.255.0"), "route -n prints the table with masks")
	var swap := Shell.new(_scenario())
	swap.run("ip route add 10.0.3.0/24 via 10.0.0.66")
	var bad := swap.sys.reachable("10.0.3.7")
	swap.run("ip route replace 10.0.3.0/24 via 10.0.0.9")
	_check(not bad and swap.sys.reachable("10.0.3.7") and swap.sys.routes.size() == 2
		and swap.run("ip route change 10.9.9.0/24 via 10.0.0.9").contains("No such file"),
		"ip route replace swaps a dead gateway; change needs a route that exists")


func _test_shell_features() -> void:
	var sh := Shell.new(_scenario())
	_check(sh.run("ps aux | grep virus") == "repair        42 97.0 12.0 /tmp/virus.exe", "a pipe into grep filters lines")
	_check(sh.run("grep -n -i VIRUS notes.txt") == "1:the virus hides in memory", "grep -n -i")
	_check(sh.run("grep -E 'started|hides' notes.txt logs/boot.log").split("\n").size() == 2, "grep -E over two files")
	_check(sh.run("kil 42") == "kil: command not found. Did you mean 'kill'?", "a typo gets a suggestion")
	_check(sh.run("man chmod").begins_with("chmod -") and sh.run("man zzz") == "No manual entry for zzz", "man pages")
	_check(ShellCompletion.complete(sh, "pin").line == "ping " and ShellCompletion.complete(sh, "ki").line == "kill",
		"Tab completes a command as far as the matches agree")
	_check(ShellCompletion.complete(sh, "cat no").line == "cat notes.txt ", "Tab completes a file")
	_check(ShellCompletion.complete(sh, "cd lo").line == "cd logs/", "Tab completes a folder with /")
	_check(ShellCompletion.complete(sh, "cat logs/b").line == "cat logs/boot.log ", "Tab completes inside a folder")
	_check(sh.history_older() == "man zzz" and sh.history_older() == "man chmod" and sh.history_newer() == "man zzz"
		and sh.history_newer() == "", "Up and Down walk the history")
	_check(sh.run("hint").begins_with("hint 1/2") and sh.run("hint").begins_with("hint 2/2"), "hints come one by one")
	var cleared := [false]
	sh.cleared.connect(func() -> void: cleared[0] = true)
	sh.run("clear")
	_check(cleared[0], "clear asks the screen to empty")


func _test_goal() -> void:
	var sh := Shell.new(_scenario())
	var done := [0]
	sh.committed.connect(func() -> void: done[0] += 1)
	var rejected := sh.run("commit")
	_check(rejected.begins_with("commit: rejected") and rejected.contains("virus.exe") and done[0] == 0,
		"commit refuses and says what is left")
	sh.run("pkill -9 virus")
	sh.run("ip route add 10.0.3.0/24 via 10.0.0.9")
	sh.run("bash repair.sh")
	_check(TerminalGoal.is_met(sh.sys), "any path to the end state meets the goal")
	_check(sh.run("commit").contains("repair verified") and done[0] == 1, "commit finishes the task once")
	_check(sh.run("commit").contains("nothing to commit") and done[0] == 1, "a second commit changes nothing")


## The usage line, read from the command group without a class_name.
class ProcessCommandsTestShim:
	const USAGE := "kill: usage: kill [-s sigspec | -n signum | -sigspec] pid | jobspec ... or kill -l [sigspec]"
