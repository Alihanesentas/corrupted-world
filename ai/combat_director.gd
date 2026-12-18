class_name CombatDirector
extends Node
## Keeps a fight around one target (the player) readable (x, 17 Dec 2026). Every enemy that
## fights the target, Bugs and Worms alike, is a member here:
## - Turns: at most max_attackers members attack at once, and two turns start at least
##   attack_gap apart, so hits never land all in the same moment.
## - Ring: members without a turn wait on one shared ring of ring_radius around the target,
##   spread out at equal angles. The ring slowly turns (they circle the target) and now and
##   then one member steps in and back (a feint).
## - One queue (x, 18 Dec 2026, B6): a boss fight sets one_queue() so the boss and its
##   minions attack one at a time, the next turn waiting attack_gap after the last one ended,
##   and a member that asks for priority (the boss) goes before the others.
## Lives as a child of its target; enemies find it with CombatDirector.of(target).

const NODE_NAME := &"CombatDirector"

@export_group("Turns")
## Members that may attack the target at the same time (x: 3, then 4 after the play test).
@export_range(1, 8) var max_attackers: int = 4
## Seconds between two turns starting.
@export_range(0.0, 2.0, 0.05) var attack_gap: float = 0.35
## The gap also runs from the end of each turn (one_queue: no hit right after another).
@export var gap_after_turn: bool = false

@export_group("Ring")
## Distance from the target where waiting members stand, in metres.
@export var ring_radius: float = 3.0
## How fast the ring turns around the target, degrees per second.
@export var orbit_speed_deg: float = 14.0
## Seconds between changes of the turning direction.
@export var orbit_flip_time: float = 6.0
## How fast members ease toward equal angles on the ring (per second).
@export var spread_rate: float = 2.0
## A place moves onto the walk map only if the map is this close (metres); else it stays.
@export var map_snap_limit: float = 2.0

@export_group("Feint")
## Seconds a member waits between two feints (random in this range).
@export var feint_every: Vector2 = Vector2(2.5, 6.0)
## Seconds one feint takes (in and back out).
@export var feint_time: float = 0.7
## How far a feint steps toward the target, in metres.
@export var feint_depth: float = 1.2
## Members feinting at the same time.
@export_range(0, 4) var max_feinting: int = 1

## The node this fight is around.
var target: Node3D
## Member -> its place on the ring as an angle, relative to the ring's turn.
var _angles: Dictionary = {}
## Member -> seconds until its next feint.
var _feint_wait: Dictionary = {}
## Member -> seconds left of its running feint.
var _feinting: Dictionary = {}
var _attackers: Array[Node3D] = []
var _gap_left: float = 0.0
var _turn: float = 0.0
var _orbit_dir: float = 1.0
var _flip_left: float = 0.0
## The member waiting for the next turn ahead of the others, and the frame it last asked.
var _priority: Node3D
var _priority_frame: int = -10
## Turn settings from before one_queue(), for end_queue().
var _saved_turns: Array = []


## The director of `who`'s fight, made on first use (a target without one gets a default).
static func of(who: Node3D) -> CombatDirector:
	if who == null or not is_instance_valid(who):
		return null
	var director := who.get_node_or_null(NodePath(NODE_NAME)) as CombatDirector
	if director == null:
		director = CombatDirector.new()
		director.name = NODE_NAME
		who.add_child(director)
	return director


func _ready() -> void:
	target = get_parent() as Node3D
	_flip_left = orbit_flip_time


func _physics_process(delta: float) -> void:
	_forget_freed()
	_gap_left = maxf(_gap_left - delta, 0.0)
	_flip_left -= delta
	if _flip_left <= 0.0:
		_flip_left = orbit_flip_time
		_orbit_dir = -_orbit_dir
	_turn = wrapf(_turn + deg_to_rad(orbit_speed_deg) * _orbit_dir * delta, -PI, PI)
	_spread(delta)
	_update_feints(delta)


## Starts fighting: the member gets a place on the ring next to where it stands now.
func join(member: Node3D) -> void:
	if _angles.has(member):
		return
	_angles[member] = _bearing(member.global_position) - _turn
	_feint_wait[member] = randf_range(feint_every.x, feint_every.y)


## Stops fighting (lost the target, retreats, died). Gives its turn back too.
func leave(member: Node3D) -> void:
	_angles.erase(member)
	_feint_wait.erase(member)
	_feinting.erase(member)
	release_attack(member)


func has_member(member: Node3D) -> bool:
	return _angles.has(member)


func members() -> int:
	return _angles.size()


## Where this member should stand now: its place on the turning ring, pulled in while it
## feints, moved onto the walk map.
func slot_for(member: Node3D) -> Vector3:
	if not _angles.has(member):
		join(member)
	var angle: float = _angles[member] + _turn
	var radius := ring_radius
	if _feinting.has(member):
		var left: float = _feinting[member]
		var done := 1.0 - left / feint_time
		radius -= feint_depth * sin(PI * clampf(done, 0.0, 1.0))
	var point := target.global_position + Vector3(sin(angle), 0.0, cos(angle)) * radius
	var map := target.get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map) == 0 or NavigationServer3D.map_get_regions(map).is_empty():
		return point
	var on_map := NavigationServer3D.map_get_closest_point(map, point)
	# No walk map here (or nothing near): the plain ring point.
	return on_map if on_map.distance_to(point) <= map_snap_limit else point


func is_feinting(member: Node3D) -> bool:
	return _feinting.has(member)


## True if a turn is free right now (does not take it).
func can_attack(member: Node3D) -> bool:
	if _attackers.has(member):
		return true
	if _is_priority_waiting() and member != _priority:
		return false
	return _attackers.size() < max_attackers and _gap_left <= 0.0


## The member wants the next turn before the others. Ask every frame while waiting:
## a member that stops asking (it left, or attacked) lets the others go again.
func ask_priority(member: Node3D) -> void:
	_priority = member
	_priority_frame = Engine.get_physics_frames()


## One attacker at a time, `gap` seconds between the end of a turn and the next (boss fights).
func one_queue(gap: float) -> void:
	if _saved_turns.is_empty():
		_saved_turns = [max_attackers, attack_gap, gap_after_turn]
	max_attackers = 1
	attack_gap = gap
	gap_after_turn = true


## Back to the turn settings from before one_queue().
func end_queue() -> void:
	if _saved_turns.is_empty():
		return
	max_attackers = _saved_turns[0]
	attack_gap = _saved_turns[1]
	gap_after_turn = _saved_turns[2]
	_saved_turns = []
	_priority = null


## Takes a turn if one is free. The member keeps it until release_attack (or leave).
func try_take_attack(member: Node3D) -> bool:
	if _attackers.has(member):
		return true
	if not can_attack(member):
		return false
	_attackers.append(member)
	_gap_left = attack_gap
	_feinting.erase(member)
	if member == _priority:
		_priority = null
	return true


func release_attack(member: Node3D) -> void:
	if _attackers.has(member) and gap_after_turn:
		_gap_left = attack_gap
	_attackers.erase(member)


func has_turn(member: Node3D) -> bool:
	return _attackers.has(member)


func attackers() -> int:
	return _attackers.size()


## Equal angles: members are sorted around the ring, equal places are laid out from their
## average angle (so the ring as a whole does not jump) and each member eases toward its own.
func _spread(delta: float) -> void:
	var n := _angles.size()
	if n < 2:
		return
	var order: Array = _angles.keys()
	order.sort_custom(func(a: Node3D, b: Node3D) -> bool:
		return wrapf(_angles[a], 0.0, TAU) < wrapf(_angles[b], 0.0, TAU))
	var share := TAU / n
	# Circular mean of (angle - its equal share), the start of the equal layout.
	var sum := Vector2.ZERO
	for i in n:
		var rest: float = _angles[order[i]] - share * i
		sum += Vector2(cos(rest), sin(rest))
	var start := sum.angle()
	var step := clampf(spread_rate * delta, 0.0, 1.0)
	for i in n:
		var member: Node3D = order[i]
		var angle: float = _angles[member]
		_angles[member] = angle + angle_difference(angle, start + share * i) * step


## Counts down each waiting member's next feint and runs at most max_feinting at once.
func _update_feints(delta: float) -> void:
	for member: Node3D in _feinting.keys():
		_feinting[member] -= delta
		if _feinting[member] <= 0.0:
			_feinting.erase(member)
	for member: Node3D in _feint_wait.keys():
		if _attackers.has(member) or _feinting.has(member):
			continue
		_feint_wait[member] -= delta
		if _feint_wait[member] <= 0.0 and _feinting.size() < max_feinting:
			_feinting[member] = feint_time
			_feint_wait[member] = randf_range(feint_every.x, feint_every.y)


## Members freed without leave() (removed from the scene) are dropped.
func _forget_freed() -> void:
	for member in _angles.keys():
		if not is_instance_valid(member) or not member.is_inside_tree():
			_angles.erase(member)
			_feint_wait.erase(member)
			_feinting.erase(member)
	for i in range(_attackers.size() - 1, -1, -1):
		if not is_instance_valid(_attackers[i]):
			_attackers.remove_at(i)


## Angle of a point around the target, 0 along +Z.
func _bearing(point: Vector3) -> float:
	var to := point - target.global_position
	return atan2(to.x, to.z)


func _is_priority_waiting() -> bool:
	return _priority != null and is_instance_valid(_priority) \
			and Engine.get_physics_frames() - _priority_frame <= 1
