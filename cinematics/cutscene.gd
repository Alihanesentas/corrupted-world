class_name Cutscene
extends Resource
## A cinematic as data (x 19 Dec 2026, decision 5a): an id for the "seen" flag and its shots.
## CinematicDirector plays it in the live world. Add a cinematic: a new .tres, no new code.

## Remembered in user://cinematics.cfg once played to the end or skipped.
@export var id: StringName = &""
@export var shots: Array[CutsceneShot] = []


## The shots to play: all of them, or only the in_short ones once it has been seen.
func shots_for(short: bool) -> Array[CutsceneShot]:
	if not short:
		return shots
	var out: Array[CutsceneShot] = []
	for shot in shots:
		if shot.in_short:
			out.append(shot)
	return out if not out.is_empty() else shots


func length(short: bool = false) -> float:
	var total := 0.0
	for shot in shots_for(short):
		total += shot.duration
	return total
