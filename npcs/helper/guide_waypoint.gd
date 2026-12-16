class_name GuideWaypoint
extends Marker3D
## A place the Helper can lead the player to (6.2 Guide, x 15 Dec): one per region goal.
## Until the 7.1 quest flags exist, a waypoint is "open" until its region is repaired
## (Events.region_repaired). Drop it into a region scene where the region's goal is.

## The region this goal belongs to (memory, network, storage, core).
@export var region_id: StringName = &""
## Shown above the Helper while it leads the player here.
@export var display_name: String = ""

var is_done: bool = false


func _ready() -> void:
	add_to_group(&"guide_waypoint")
	Events.region_repaired.connect(_on_region_repaired)


## The text the Helper shows while leading here.
func label_text() -> String:
	var name_text := display_name if display_name != "" else String(region_id).to_upper()
	return "> " + name_text


func _on_region_repaired(id: StringName) -> void:
	if id == region_id:
		is_done = true
