class_name Dialogue
extends Resource
## What an NPC says (6.1), as data: branches in priority order. When a conversation
## starts, the first branch whose condition holds is used; the last branch should
## have no condition so there is always something to say.

## Sent with Events.dialogue_started / dialogue_finished.
@export var npc_id: StringName = &""
## Header name (shown as NAME.exe) for lines without their own speaker.
@export var speaker: String = ""
@export var branches: Array[DialogueBranch] = []


## The lines of the first usable branch; empty when none is usable.
func pick_lines() -> Array[DialogueLine]:
	var branch := pick_branch()
	if branch == null:
		return []
	return branch.lines


## The first usable branch, or null.
func pick_branch() -> DialogueBranch:
	for branch in branches:
		if branch != null and branch.is_usable():
			return branch
	return null


## The name to show for a line: its own speaker, else this dialogue's.
func speaker_of(line: DialogueLine) -> String:
	return line.speaker if not line.speaker.is_empty() else speaker
