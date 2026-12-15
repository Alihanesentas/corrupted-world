class_name WormSwarm
extends Node3D
## Keeps a group of Worms together (5.5). It shares things out and never decides for a Worm:
## one wander point for all (each Worm walks to its own offset around it), and when to close
## in or search. The places around the target and the bite turns are its SwarmRing (ring).
## Its own position is the swarm's home. Child Worms join it by themselves (Worm._join_swarm).

## A Worm noticed the target: every Worm closes in (Alerted / Wander listen).
signal swarm_alerted(target_position: Vector3)
## Nobody sees the target any more, or a sound / alarm is worth a look: go there and look around.
signal swarm_searching(search_position: Vector3)
## A new wander point was picked: walk there.
signal wander_moved(point: Vector3)

@export_group("Wander")
## Wander points are picked this far from home at most, in metres (y, 14 Dec: 8).
@export var wander_radius: float = 8.0
## Seconds the swarm waits once every Worm has arrived (y, 14 Dec: 2).
@export var wander_pause: float = 2.0
## How far apart the Worms walk around the wander point.
@export var member_spacing: float = 1.2
## Random points tried before the swarm settles for home.
@export var wander_tries: int = 8

@export_group("Search")
## Seconds the swarm looks around where the target was last seen (y, 14 Dec: 3).
@export var search_look_time: float = 3.0

@export_group("Ring")
## Radius of the ring around the target, in metres (y, 14 Dec: 2.5).
@export var surround_radius: float = 2.5
## How often the places in the ring are shared out again, in seconds (not every frame).
@export var slot_update_interval: float = 0.5
## How many Worms may bite at the same time (y, 14 Dec: 1).
@export var max_attackers: int = 1
## Seconds between one bite ending and the next Worm's turn.
@export var attack_gap: float = 0.4
## Seconds the ring may fight with no Worm in it having noticed the target (it was hit
## from out of sight, say) before the swarm gives up and searches the alarm spot.
@export var blind_time: float = 2.0
## Small markers on the places in the ring (debug builds only).
@export var debug_draw: bool = false

## Set by EnemyDebug while the F1 view is on its FULL level (works in exports too).
var debug_forced: bool = false:
	set(value):
		debug_forced = value
		if not shows_debug() and ring != null:
			ring.hide_debug()

var members: Array[Worm] = []
var is_fighting: bool = false
var is_searching: bool = false
var target: Node3D
var wander_point: Vector3
## Where the swarm was told the target is (the spot alert() got).
var alert_position: Vector3
## Places around the target and bite turns.
var ring: SwarmRing

## Worms walking to the wander point -> whether they have arrived.
var _wanderers: Dictionary = {}
var _pause_left: float = 0.0
var _point_picked: bool = false


func _ready() -> void:
	ring = SwarmRing.new()
	ring.name = "Ring"
	ring.swarm = self
	add_child(ring)


func set_home(worm: Node3D) -> void:
	global_position = worm.global_position


func join(worm: Worm) -> void:
	if not members.has(worm):
		members.append(worm)


func leave(worm: Worm) -> void:
	members.erase(worm)
	_wanderers.erase(worm)
	ring.leave(worm)


func _physics_process(delta: float) -> void:
	if _pause_left > 0.0:
		_pause_left -= delta
		if _pause_left <= 0.0:
			is_searching = false
			_move_wander_point(_random_point())


# --- Wander -----------------------------------------------------------------

## Where this Worm should walk: the wander point plus its own offset, on the walk map.
func wander_spot(worm: Worm) -> Vector3:
	if not _point_picked:
		_move_wander_point(_random_point(), false)
	var i := maxi(members.find(worm), 0)
	var offset := Vector3.ZERO
	if members.size() > 1:
		var angle := TAU * i / members.size()
		offset = Vector3(sin(angle), 0.0, cos(angle)) * member_spacing
	return on_map(wander_point + offset)


func start_wandering(worm: Worm) -> void:
	_wanderers[worm] = false


func stop_wandering(worm: Worm) -> void:
	_wanderers.erase(worm)


## Arrived, or the spot cannot be reached: both count, so the swarm never waits for ever.
func wander_arrived(worm: Worm) -> void:
	if not _wanderers.has(worm):
		return
	_wanderers[worm] = true
	if _pause_left <= 0.0 and not _wanderers.values().has(false):
		_pause_left = search_look_time if is_searching else wander_pause


func _move_wander_point(point: Vector3, announce: bool = true) -> void:
	wander_point = point
	_point_picked = true
	_pause_left = 0.0
	for w in _wanderers:
		_wanderers[w] = false
	if announce:
		wander_moved.emit(point)


## A random walkable point within wander_radius of home that a path from home reaches.
## Falls back to home, so a bad map never stops the swarm.
func _random_point() -> Vector3:
	var map := get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map) == 0:
		return global_position
	var home := NavigationServer3D.map_get_closest_point(map, global_position)
	for i in wander_tries:
		var angle := randf() * TAU
		var r := sqrt(randf()) * wander_radius
		var goal := NavigationServer3D.map_get_closest_point(map, global_position + Vector3(sin(angle), 0.0, cos(angle)) * r)
		var path := NavigationServer3D.map_get_path(map, home, goal, true)
		if not path.is_empty() and path[path.size() - 1].distance_to(goal) < 0.5 and goal.distance_to(global_position) <= wander_radius + 1.0:
			return goal
	return home


## Ring markers drawn: the Inspector flag (debug builds) or the F1 view.
func shows_debug() -> bool:
	return (debug_draw and OS.is_debug_build()) or debug_forced


## The swarm's mode as one word, for debug text.
func mode_name() -> String:
	if is_fighting:
		return "fighting"
	return "searching" if is_searching else "wandering"


# --- Alert and search -------------------------------------------------------

## Called by the Worm that noticed the target (Alerted) or was hit by it.
func alert(target_position: Vector3, new_target: Node3D) -> void:
	if new_target != null:
		target = new_target
	if is_fighting:
		return
	alert_position = target_position
	is_fighting = true
	is_searching = false
	_pause_left = 0.0
	swarm_alerted.emit(target_position)


## Everyone goes to the spot at run speed and looks around, then wanders from home again.
## Every Worm hears the same sound or alarm: a search of the same spot is not started twice.
func search(search_position: Vector3) -> void:
	if is_searching and not is_fighting and on_map(search_position).distance_to(wander_point) < 1.0:
		return
	is_fighting = false
	is_searching = true
	ring.clear()
	swarm_searching.emit(search_position)
	_move_wander_point(on_map(search_position))


## A Worm in the ring lost sight of the target. Search only if no Worm in the ring still sees it.
func report_lost(seen_position: Vector3) -> void:
	if not is_fighting:
		return
	for w in ring.worms():
		if w.perception.is_alerted:
			return
	search(seen_position)


# --- Helpers ----------------------------------------------------------------

func on_map(point: Vector3) -> Vector3:
	var map := get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map) == 0:
		return point
	return NavigationServer3D.map_get_closest_point(map, point)
