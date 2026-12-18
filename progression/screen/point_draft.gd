class_name PointDraft
extends RefCounted
## Stat points the player has placed on the Tab screen (7.5) but not applied yet.
## Nothing reaches Progression until apply(); clear() throws the draft away.

var _pending: Dictionary[StatBlock.Stat, int] = {}


func count(stat: StatBlock.Stat) -> int:
	return _pending.get(stat, 0)


func total() -> int:
	var sum := 0
	for stat in _pending:
		sum += _pending[stat]
	return sum


func is_empty() -> bool:
	return total() == 0


## Places one point on `stat` if `unspent` still has one free. False when none is left.
func add(stat: StatBlock.Stat, unspent: int) -> bool:
	if total() >= unspent:
		return false
	_pending[stat] = count(stat) + 1
	return true


## Takes back one placed point from `stat`. False when there is none on it.
func remove(stat: StatBlock.Stat) -> bool:
	if count(stat) <= 0:
		return false
	_pending[stat] = count(stat) - 1
	return true


func clear() -> void:
	_pending.clear()


## Spends every placed point through `progression` (Progression.spend_point), then empties
## the draft. Returns how many points were spent.
func apply(progression: Node) -> int:
	var spent := 0
	for stat in _pending:
		for i in _pending[stat]:
			if progression.spend_point(stat):
				spent += 1
	_pending.clear()
	return spent
