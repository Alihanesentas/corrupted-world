class_name LinuxSetupPanel
extends VBoxContainer
## The main menu's line about the real Linux terminal (x 19 Dec 2026, Docker setup a). It
## checks Docker off the main thread and shows one of: ready; "needs Docker" with Install
## (or Start) and Not now; or, after Not now, a quiet line with Set up. Install runs the
## platform's installer (DockerSetup.plan) and shows its last output lines; when it ends the
## panel checks again. Until Docker answers, every terminal uses the built-in shell.

const DIM := Color(0.45, 0.6, 0.5, 1)
const OUTPUT_LINES := 3

## Set by tests to skip the real check: &"ready", &"stopped" or &"missing".
var forced_status: StringName = &""
var state: StringName = &"checking"
var _line: Label
var _log: Label
var _row: HBoxContainer
var _act: Button
var _later: Button
var _plan: Dictionary = {}
var _session: LinuxSession
var _output: PackedStringArray = []
## The running Docker check in the WorkerThreadPool, or -1.
var _task: int = -1


func _ready() -> void:
	add_theme_constant_override(&"separation", 4)
	_line = _label(DIM)
	_log = _label(Color(0.35, 0.5, 0.4, 1))
	_log.visible = false
	_row = HBoxContainer.new()
	add_child(_row)
	_act = _button("> install docker")
	_later = _button("> not now")
	_act.pressed.connect(_on_act)
	_later.pressed.connect(_on_later)
	set_process(false)
	if not DockerLinux.enabled and forced_status == &"":
		visible = false  # headless runs and CORRUPTED_LINUX=0: no real Linux, nothing to set up
		return
	check()


## Asks Docker again (off the main thread, since docker can take a second to answer).
func check() -> void:
	state = &"checking"
	_show()
	if forced_status != &"":
		_on_status(forced_status, DockerSetup.plan("macOS", forced_status,
			{"brew": "/opt/homebrew/bin/brew", "colima": "/opt/homebrew/bin/colima"}))
		return
	_finish_task()
	_task = WorkerThreadPool.add_task(func() -> void:
		var found := DockerSetup.status()
		var plan := {} if found == &"ready" else DockerSetup.plan(OS.get_name(), found,
			DockerSetup.tools())
		_on_status.call_deferred(found, plan))


## Every pool task must be waited for: one left behind crashes Godot when the game closes.
func _finish_task() -> void:
	if _task != -1:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


func _exit_tree() -> void:
	_finish_task()


func _on_status(found: StringName, plan: Dictionary) -> void:
	_finish_task()
	state = found
	_plan = plan
	DockerLinux.forget()
	_show()


func _show() -> void:
	_row.visible = false
	match state:
		&"checking":
			_line.text = "> real linux: checking for docker..."
		&"ready":
			_line.text = "> real linux: ready (terminals open a real shell)"
		&"installing":
			_line.text = "> " + String(_plan.get("note", "installing...")).to_lower()
		_:
			if DockerSetup.dismissed():
				_line.text = "> real linux: off, terminals use the built-in shell"
				_act.text = "> set up real linux"
				_later.visible = false
			else:
				_line.text = "> the real linux terminal needs docker. until then the built-in "\
					+ "shell runs."
				_act.text = "> start docker" if state == &"stopped" else "> install docker"
				_later.visible = true
			if String(_plan.get("program", "")) == "" and not _plan.is_empty():
				_line.text += "\n> " + String(_plan.note).to_lower()
				_act.text = "> check again"
			_row.visible = true


func _on_act() -> void:
	DockerSetup.set_dismissed(false)
	var program := String(_plan.get("program", ""))
	if program == "" or state == &"ready":
		check()
		return
	_session = LinuxSession.new()
	if not _session.start(program, _plan.args):
		_line.text = "> could not start %s" % program.get_file()
		return
	state = &"installing"
	_output.clear()
	_log.text = ""
	_log.visible = true
	set_process(true)
	_show()


func _on_later() -> void:
	DockerSetup.set_dismissed(true)
	_show()


func _process(_delta: float) -> void:
	if _session == null:
		set_process(false)
		return
	for line in _session.read():
		if line.strip_edges() != "":
			_output.append(line.strip_edges())
	_output = _output.slice(maxi(0, _output.size() - OUTPUT_LINES))
	_log.text = "\n".join(_output)
	if not _session.is_running():
		_session = null
		set_process(false)
		check()


func _label(color: Color) -> Label:
	var l := Label.new()
	l.add_theme_color_override(&"font_color", color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(l)
	return l


func _button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_row.add_child(b)
	return b


## The visible buttons' texts (for tests).
func texts() -> Array:
	var out := []
	if not _row.visible:
		return out
	for b: Button in [_act, _later]:
		if b.visible:
			out.append(b.text)
	return out
