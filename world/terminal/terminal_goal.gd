class_name TerminalGoal
extends RefCounted
## Checks a TerminalScenario's goal against the VirtualSystem's state (C2): only the end state
## counts, never which commands got there.


## The goal conditions that do not hold yet, in plain words ([] when the task is done).
static func unmet(sys: VirtualSystem) -> PackedStringArray:
	var out: PackedStringArray = []
	for condition in sys.scenario.goal:
		var kind := condition.get_slice(":", 0)
		var what := condition.substr(kind.length() + 1)
		match kind:
			"killed":
				if sys.has_process(what):
					out.append("process '%s' is still running" % what)
			"reachable":
				if not sys.reachable(sys.ip_of(what)):
					out.append("%s cannot be reached" % what)
			"ran":
				if what not in sys.ran:
					out.append("%s has not run" % what.get_file())
			"exec":
				if not sys.is_executable(what):
					out.append("%s is not executable" % what.get_file())
			"solved":
				if not sys.circuit_solved:
					out.append("the circuit has not passed its test")
			"missing":
				if sys.is_file(what):
					out.append("%s still exists" % what.get_file())
			"exists":
				if not sys.is_file(what):
					out.append("%s was deleted ('exit' and open the terminal again to undo)"
						% what.get_file())
			_:
				push_warning("TerminalGoal: unknown condition '%s'" % condition)
	return out


static func is_met(sys: VirtualSystem) -> bool:
	return unmet(sys).is_empty()
