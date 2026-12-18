extends Node3D
## Root of the world (world.tscn). Brings the enemy walk map (WorldNavigation, task 1.10) into
## the real game: scenes that already hold their own walk map (test scenes, playtest) keep it,
## so the map is never loaded twice.

const WORLD_NAVIGATION := preload("res://world/navigation/world_navigation.tscn")

## Turn off to never add the walk map from here.
@export var add_walk_map: bool = true


func _ready() -> void:
	# Deferred: a sibling WorldNavigation joins its group in its own _ready, which may come after ours.
	_add_walk_map_if_missing.call_deferred()


## Headless tests and the navmesh baker run without a current scene: they set up the walk map
## themselves, so nothing is added there.
func _add_walk_map_if_missing() -> void:
	if not add_walk_map or get_tree().current_scene == null:
		return
	if get_tree().get_first_node_in_group(&"world_navigation") != null:
		return
	var nav := WORLD_NAVIGATION.instantiate()
	nav.name = &"WorldNavigation"
	add_child(nav)
