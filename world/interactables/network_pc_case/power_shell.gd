extends Shell
## The maintenance prompt accepts one diagnostic, independent of the final routing shell.

signal verified
var _answer: String


func _init(scenario: TerminalScenario, answer: String) -> void:
	super(scenario)
	_answer = answer


func run(line: String) -> String:
	var command := " ".join(line.strip_edges().replace("\t", " ").split(" ", false))
	match command:
		"", "hint", "exit", "logout":
			return super(command)
		"help":
			return "Enter the Network Expert's command. Use 'hint' for a reminder or 'exit' to leave."
		_ when command == _answer:
			var reply := super(command)
			if last_status == 0 and not committed_once:
				committed_once = true
				verified.emit()
			return reply
		_:
			history.append(line)
			_history_at = history.size()
			last_status = 1
			return "ERROR: Incorrect maintenance command. Type 'hint' or try again."
