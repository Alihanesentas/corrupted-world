extends Node3D
## Enemy walk map (task 1.10): the main navmesh plus one region per door, every door closed at start.
## Stage 7.1 opens a door with set_door_open(). How to rebuild: world/navigation/README.md.

@onready var _doors: Node3D = $Doors

## Door names that are open now.
var _open: Dictionary[StringName, bool] = {}


## SlidingBarrier (7.1) reaches the walk map through this group, without a reference.
func _ready() -> void:
	add_to_group(&"world_navigation")


## Opens or closes a door for enemy paths. A piece shared by two doors (the dead link return
## passage) opens only when both are open. Door names: README.md.
func set_door_open(door: StringName, open: bool) -> void:
	var known := false
	_open[door] = open
	for region: NavigationRegion3D in _doors.get_children():
		var names: Array = region.get_meta(&"doors", [])
		if door in names:
			known = true
			region.enabled = names.all(func(n: StringName) -> bool: return _open.get(n, false))
	if not known:
		push_warning("Unknown door: %s" % door)
