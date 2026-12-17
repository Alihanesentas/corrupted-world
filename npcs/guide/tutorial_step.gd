class_name TutorialStep
extends Resource
## One step of the Guide's tutorial (6.3): a line of text and the actions that finish it.
## In the text, {action} becomes that action's keys from the Input Map ("{jump}" → "[Space]"),
## so a key change in project.godot never leaves the tutorial out of date.

## What the Guide says. {action_name} is replaced with the action's keys.
@export_multiline var text: String = ""
## Pressing any one of these finishes the step.
@export var done_actions: PackedStringArray = []


## The text with every {action} replaced by its keys.
func display_text() -> String:
	return TutorialStep.fill_keys(text)


## Replaces {action} with "[KEYS]" for every action the Input Map has; unknown names stay.
static func fill_keys(line: String) -> String:
	var regex := RegEx.create_from_string("\\{([a-z_0-9]+)\\}")
	var out := line
	for found in regex.search_all(line):
		var action := found.get_string(1)
		if InputMap.has_action(action):
			out = out.replace(found.get_string(), "[%s]" % ControlsList.action_keys(action))
	return out
