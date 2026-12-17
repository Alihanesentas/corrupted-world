class_name DialogueCondition
extends Resource
## When a DialogueBranch may be used (6.1). Reads the run's state from RegionState
## (repair flags) and Progression (level); every filled field must hold. An empty
## condition always holds.

## Each of these regions must be repaired (&"memory", &"network", &"storage").
@export var repaired: Array[StringName] = []
## None of these regions may be repaired yet.
@export var not_repaired: Array[StringName] = []
## Every region must be repaired (the Core is open).
@export var all_regions: bool = false
## The player's level must be at least this (1 = any level).
@export_range(1, 99) var min_level: int = 1


func is_met() -> bool:
	for region in repaired:
		if not RegionState.is_repaired(region):
			return false
	for region in not_repaired:
		if RegionState.is_repaired(region):
			return false
	if all_regions and not RegionState.all_repaired():
		return false
	return Progression.level >= min_level
