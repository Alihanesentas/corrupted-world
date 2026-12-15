class_name TakedownData
extends Resource
## A takedown (4.14): a short chain of moves on a staggered enemy, ending in a kill.
## The player's Takedown state plays it; PlayerTakedown picks which one.

## Shown on the HUD when it starts.
@export var display_name: String = "TAKEDOWN"
@export var beats: Array[TakedownBeat] = []
## Metres between the player and the enemy while it plays.
@export var stand_distance: float = 1.3

@export_group("Camera")
## Camera distance during the close-up (normal play is about 15 m).
@export var camera_distance: float = 5.0
## Degrees the view turns around the fight (the side is picked at random).
@export var camera_yaw: float = 35.0
## Camera pitch during the close-up, lower = more from the side.
@export_range(15.0, 89.0) var camera_pitch: float = 30.0

@export_group("Final blow")
## Game speed right after the killing blow.
@export_range(0.05, 1.0) var final_slow_scale: float = 0.2
## Real seconds of that slow motion.
@export var final_slow_time: float = 0.6


## Game seconds from the first move to the end of the last.
func total_duration() -> float:
	var total := 0.0
	for beat in beats:
		total += beat.duration
	return total
