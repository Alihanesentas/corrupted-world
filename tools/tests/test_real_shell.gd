extends SceneTree
## Headless test for the bash-like shell (12.1, "a real Linux shell", x 19 Dec 2026):
## redirection, ;/&&/||, $VAR/$?/~/globs, quotes, the Linux layout (/etc, /proc, /usr/bin),
## root-owned files, and the coreutils (head, wc, sort, uniq, find, mkdir, cp, mv, which).
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_real_shell.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

const EXPECTED_CHECKS := 19

var failures := 0
var checks := 0
var sh: Shell


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	sh = Shell.new(load("res://world/terminal/scenarios/memory.tres"))
	_test_operators()
	_test_expansion()
	_test_layout()
	_test_coreutils()
	_check("all %d checks ran (got %d)" % [EXPECTED_CHECKS, checks], checks == EXPECTED_CHECKS)
	print("RESULT: ", "OK" if failures == 0 else "%d FAILED" % failures)
	quit(1 if failures > 0 else 0)


func _test_operators() -> void:
	_eq("> writes, >> appends, the screen stays empty",
		"echo one > /tmp/f; echo two >> /tmp/f; cat /tmp/f", "one\ntwo")
	_eq("&& runs only after success, || only after failure", "lss && echo A || echo B",
		"lss: command not found. Did you mean 'ls'?\nB")
	_eq("$? is 1 after a failure, 0 after success", "cat nope; echo $?; true; echo $?",
		"cat: nope: No such file or directory\n1\n0")
	_eq("grep with no match fails", "grep zzz README || echo none", "none")
	_eq("> into a missing folder", "echo x > /nodir/f", "bash: /nodir/f: No such file or directory")
	_eq("a lone ; is a syntax error", "echo a ; ;", "bash: syntax error near unexpected token `;'")


func _test_expansion() -> void:
	_eq("~, $HOME and $USER expand", "echo ~ $HOME $USER", "/home/repair /home/repair repair")
	_eq("single quotes stay literal, double quotes expand", "echo '$HOME' \"$HOME\"",
		"$HOME /home/repair")
	_eq("export sets a variable, ${A} too", "export A=5; echo $A ${A}x", "5 5x")
	_eq("* matches names in a folder", "ls /etc/host*", "/etc/hostname\n/etc/hosts")


func _test_layout() -> void:
	_check("ls / shows the Linux folders",
		Array(sh.run("ls /").split("\n")).has("proc/") and sh.run("ls /").contains("usr/"))
	_check("/proc lists the PIDs, a kill removes one",
		sh.run("ls /proc").contains("1337/") and sh.run("kill -9 1337; ls /proc").find("1337") < 0)
	_eq("/etc files are root's", "rm /etc/passwd",
		"rm: cannot remove '/etc/passwd': Permission denied")
	_eq("which finds programs, not builtins", "which ls cd", "/usr/bin/ls")
	_eq("a full path runs the program", "/usr/bin/whoami", "repair")


func _test_coreutils() -> void:
	_eq("head -n and tail", "head -n 1 README; cat README | tail -1",
		"MEMORY NODE - REPAIR TICKET\n" + sh.run("cat README").split("\n")[-1])
	_eq("wc -l counts lines from a pipe", "cat README | wc -l", "6")
	_eq("sort then uniq -c", "echo b > s; echo a >> s; echo b >> s; sort s | uniq -c",
		"      1 a\n      2 b")
	_eq("mkdir -p, touch, cp, mv and find",
		"mkdir -p a/b && touch a/b/c && cp a/b/c a/d && mv a/d e; find a; ls e",
		"a\na/b\na/b/c\ne")


func _eq(label: String, line: String, want: String) -> void:
	var got := sh.run(line)
	_check("%s%s" % [label, "" if got == want else " (got %s)" % JSON.stringify(got)], got == want)


func _check(label: String, ok: bool) -> void:
	checks += 1
	if not ok:
		failures += 1
	print("PASS  " if ok else "FAIL  ", label)
