extends SceneTree
## Headless test for the small sqlite3 (12.1): .tables and .schema list what is there, SELECT
## reads columns with WHERE, ORDER BY and LIMIT in sqlite3's list mode, and wrong input gets
## sqlite3's own errors. Uses the disk-full event's write journal.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_sqlite.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

const EXPECTED_CHECKS := 10
const DB := "/var/lib/db/records.db"

var failures := 0
var checks := 0


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var event: SystemEvent = load("res://world/events/event_storage.tres")
	var sh := Shell.new(event.scenario)
	var q := func(sql: String) -> String: return sh.run("sqlite3 %s \"%s\"" % [DB, sql])
	_check(".tables lists the journal", q.call(".tables") == "writes")
	_check(".schema shows the columns", q.call(".schema writes") == "CREATE TABLE writes(pid, path, mb);")
	_check("WHERE pid = 666 gives the virus's two files",
		q.call("SELECT path FROM writes WHERE pid = 666") ==
		"/var/tmp/.cache/core.dump\n/var/tmp/.cache/swap.bin")
	_check("ORDER BY mb DESC LIMIT 1 finds the biggest",
		q.call("select pid, path from writes order by mb desc limit 1;") ==
		"666|/var/tmp/.cache/core.dump")
	_check("LIKE with % matches part of a path",
		q.call("SELECT pid FROM writes WHERE path LIKE '%lock%'") == "1102")
	_check("unknown table", q.call("SELECT * FROM files").contains("no such table: files"))
	_check("unknown column", q.call("SELECT owner FROM writes").contains("no such column: owner"))
	_check("not SQL", q.call("DELETE FROM writes").contains("syntax error"))
	_check("a plain file is not a database",
		sh.run("sqlite3 /home/repair/notes.txt .tables") == "Error: file is not a database")
	_check("man and help know sqlite3",
		sh.run("man sqlite3").contains("ORDER BY") and sh.run("help").contains("sqlite3"))
	_check("all %d checks ran (got %d)" % [EXPECTED_CHECKS, checks], checks == EXPECTED_CHECKS)
	print("RESULT: ", "OK" if failures == 0 else "%d FAILED" % failures)
	quit(1 if failures > 0 else 0)


func _check(label: String, ok: bool) -> void:
	checks += 1
	if not ok:
		failures += 1
	print("PASS  " if ok else "FAIL  ", label)
