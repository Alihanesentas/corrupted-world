class_name DialogueBranch
extends Resource
## One version of a conversation (6.1): the lines said while its condition holds.

## Empty = always usable (put such a branch last, as the fallback).
@export var condition: DialogueCondition
@export var lines: Array[DialogueLine] = []


func is_usable() -> bool:
	return condition == null or condition.is_met()
