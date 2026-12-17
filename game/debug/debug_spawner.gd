class_name DebugSpawner
extends Node3D
## Play-test tool: puts Bugs, a Worm swarm, the Helper and guide points into the running game
## with the debug_* actions, so every system can be tried without placing them in a region.
## Everything it makes goes under its Spawned child, which debug_clear empties.

@export var player: Player
@export var bug_scene: PackedScene
@export var worm_scene: PackedScene
@export var helper_scene: PackedScene

## Enemies appear this far in front of the player, in metres.
@export var spawn_distance: float = 8.0
@export var worms_per_swarm: int = 3
## How far apart the Worms of one swarm start.
@export var worm_spacing: float = 1.2
## Bugs standing guard around a trapped Helper, and how far from it.
@export var trap_guards: int = 2
@export var trap_guard_radius: float = 3.0

@onready var _spawned: Node3D = $Spawned


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("debug_spawn_bug"):
		_spawn_bug(_point_ahead())
	elif event.is_action_pressed("debug_spawn_swarm"):
		_spawn_swarm(_point_ahead())
	elif event.is_action_pressed("debug_spawn_helper"):
		_spawn_helper(_point_beside(), false)
	elif event.is_action_pressed("debug_spawn_trapped"):
		_spawn_trap(_point_ahead())
	elif event.is_action_pressed("debug_guide_point"):
		_drop_guide_point(player.global_position)
	elif event.is_action_pressed("debug_clear"):
		for child in _spawned.get_children():
			child.queue_free()
	elif event.is_action_pressed("debug_kill"):
		player.health.kill()


func _spawn_bug(at: Vector3) -> void:
	var bug := bug_scene.instantiate() as Node3D
	bug.position = at  # set before entering the tree: Bug remembers its home on the next frame
	_spawned.add_child(bug)


func _spawn_swarm(at: Vector3) -> void:
	var swarm := WormSwarm.new()
	swarm.name = "Swarm"
	swarm.position = at
	_spawned.add_child(swarm, true)
	for i in worms_per_swarm:
		var worm := worm_scene.instantiate() as Node3D
		var angle := TAU * i / worms_per_swarm
		worm.position = Vector3(cos(angle), 0.0, sin(angle)) * worm_spacing
		swarm.add_child(worm)  # each Worm joins its parent swarm by itself


## Only one Helper at a time: a new one replaces the old.
func _spawn_helper(at: Vector3, trapped: bool) -> void:
	for child in _spawned.get_children():
		if child is Helper:
			child.queue_free()
	var helper := helper_scene.instantiate() as Helper
	helper.starts_trapped = trapped  # read in the Helper's _ready
	helper.position = at
	_spawned.add_child(helper)


## The rescue scene from Memory: a trapped Helper with Bugs guarding it.
func _spawn_trap(at: Vector3) -> void:
	_spawn_helper(at, true)
	for i in trap_guards:
		var angle := TAU * i / trap_guards
		_spawn_bug(_on_navmesh(at + Vector3(cos(angle), 0.0, sin(angle)) * trap_guard_radius))


## A goal the Helper can lead to (Guide): walk away, stand still, and it shows the way back.
func _drop_guide_point(at: Vector3) -> void:
	var point := GuideWaypoint.new()
	point.region_id = &"debug"
	point.display_name = "DEBUG POINT"
	point.position = at
	var label := Label3D.new()
	label.text = "[ GUIDE ]"
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position.y = 1.5
	point.add_child(label)
	_spawned.add_child(point)


func _point_ahead() -> Vector3:
	return _on_navmesh(player.global_position + player.forward() * spawn_distance)


func _point_beside() -> Vector3:
	return _on_navmesh(player.global_position + player.forward().cross(Vector3.UP) * 2.0)


## Snaps a point to the enemy walk map so nothing spawns inside a wall.
func _on_navmesh(point: Vector3) -> Vector3:
	var map := get_world_3d().navigation_map
	var snapped := NavigationServer3D.map_get_closest_point(map, point)
	return snapped if snapped != Vector3.ZERO else point
