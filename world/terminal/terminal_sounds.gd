class_name TerminalSounds
## Which UiSfx role (12.18 set) a terminal moment plays (12.1). Keys already click through the
## panel's keyboard, so only results get a sound: a verified commit "ok", a rejected commit or a
## shell error "error", a ping that got answers "ping". Ordinary output stays quiet, so the
## sounds keep meaning something.

## Words a shell error line carries (bash and coreutils spellings).
const ERROR_MARKS: PackedStringArray = ["command not found", "Permission denied",
	"No such file or directory", "invalid option", "commit: rejected", "Unreachable",
	"100% packet loss"]


## The role for `line` typed in the shell and the `output` it gave; &"" for none.
static func for_shell(line: String, output: String) -> StringName:
	if line.strip_edges() == "":
		return &""
	if output.contains("repair verified"):
		return &"ok"
	for mark in ERROR_MARKS:
		if output.contains(mark):
			return &"error"
	if output.contains("bytes from"):
		return &"ping"
	return &""


## Plays `role` unless it is empty; returns it, so the screens can remember the last one.
static func play(role: StringName) -> StringName:
	if role != &"":
		UiSfx.play(role)
	return role
