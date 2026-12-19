class_name LinuxSession
extends RefCounted
## A real program on the other end of a terminal screen (gömülü Linux, x 19 Dec 2026): a
## shell in a Docker container, over ssh, or any command that reads lines and prints text.
## Godot's OS.execute_with_pipe runs it without blocking; the screen sends each typed line
## and reads what came back every frame. After a line the session sends an end marker, so the
## screen knows when the command finished, its exit status and the folder the shell is in.

## Printed after each command: MARK + "<status>:<working folder>".
const MARK := "__CW_END__"

var pid: int = -1
var _io: FileAccess
var _err: FileAccess
var _pending: String = ""


## Starts `program` with `args`. False if it could not start.
func start(program: String, args: PackedStringArray) -> bool:
	var pipes := OS.execute_with_pipe(program, args, false)
	if pipes.is_empty():
		return false
	_io = pipes.stdio
	_err = pipes.stderr
	pid = int(pipes.pid)
	return true


func is_running() -> bool:
	return pid > 0 and OS.is_process_running(pid)


## Runs one typed line; read() later gives its output, then a marker line.
func send_line(line: String) -> void:
	send_raw("%s\necho \"%s$?:$PWD\"\n" % [line, MARK])


func send_raw(text: String) -> void:
	if _io == null:
		return
	_io.store_string(text)
	_io.flush()


## Whole lines printed since the last call (stdout and stderr together); a half line waits.
func read() -> PackedStringArray:
	if _io == null:
		return PackedStringArray()
	for pipe in [_io, _err]:
		var chunk := (pipe as FileAccess).get_buffer(65536)
		if chunk.size() > 0:
			_pending += chunk.get_string_from_utf8()
	var cut := _pending.rfind("\n")
	if cut < 0:
		return PackedStringArray()
	var lines := _pending.substr(0, cut).split("\n")
	_pending = _pending.substr(cut + 1)
	return lines


## A marker line as {"status": int, "cwd": String}; empty for any other line.
static func parse_mark(line: String) -> Dictionary:
	var at := line.find(MARK)
	if at < 0:
		return {}
	var rest := line.substr(at + MARK.length())
	var colon := rest.find(":")
	return {"status": int(rest.substr(0, colon)), "cwd": rest.substr(colon + 1)}


func stop() -> void:
	if is_running():
		OS.kill(pid)
	pid = -1
	_io = null
	_err = null
