class_name StoryReel
extends Resource
## A story animation as data (x 23 Dec 2026): an id for the "seen" flag and its panels, played
## by StoryPlayer. The intro and outro are two reels; a new story is a new .tres, no new code.

## Remembered in user://cinematics.cfg (CinematicDirector's seen flags) once played or skipped.
@export var id: StringName = &""
@export var panels: Array[StoryPanel] = []


## The panels to play: all, or only the in_short ones once the reel has been seen.
func panels_for(short: bool) -> Array[StoryPanel]:
	if not short:
		return panels
	var out: Array[StoryPanel] = []
	for panel in panels:
		if panel.in_short:
			out.append(panel)
	return out if not out.is_empty() else panels


func length(short: bool = false) -> float:
	var total := 0.0
	for panel in panels_for(short):
		total += panel.duration
	return total
