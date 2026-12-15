class_name SwarmRing
extends Node
## The fighting half of a WormSwarm (5.5): places at equal angles in a ring around the target,
## each Worm getting the nearest free one, and the bite turns (only max_attackers at a time).
## Created by its WormSwarm; the values are the swarm's @exports (Ring group).

var swarm: WormSwarm

## Worms in the ring (Surround, Attack) -> their place.
var _slots: Dictionary = {}
var _slot_left: float = 0.0
var _attackers: Array[Worm] = []
var _gap_left: float = 0.0
var _blind_for: float = 0.0
var _debug: SwarmDebug


func _physics_process(delta: float) -> void:
	_gap_left = maxf(_gap_left - delta, 0.0)
	if _slots.is_empty():
		_blind_for = 0.0
		return
	_check_blind(delta)
	_slot_left -= delta
	if _slot_left <= 0.0:
		_slot_left = swarm.slot_update_interval
		_share()


## Fighting blind: nobody in the ring has noticed the target for blind_time, so no Worm will
## ever lose sight of it (target_lost). The swarm searches where the alarm came from instead.
func _check_blind(delta: float) -> void:
	for w: Worm in _slots:
		if w.perception.is_alerted:
			_blind_for = 0.0
			return
	_blind_for += delta
	if _blind_for >= swarm.blind_time:
		_blind_for = 0.0
		swarm.search(swarm.alert_position)


func enter(worm: Worm) -> void:
	if not _slots.has(worm):
		_slots[worm] = worm.global_position
		_slot_left = 0.0


func leave(worm: Worm) -> void:
	_slots.erase(worm)
	release_attack(worm)
	_slot_left = 0.0


func clear() -> void:
	_slots.clear()
	_attackers.clear()
	hide_debug()


## Hides the place markers (debug view switched off); they come back on the next share.
func hide_debug() -> void:
	if _debug != null:
		_debug.clear()


func worms() -> Array:
	return _slots.keys()


## This Worm's place in the ring. A Worm new to the ring gets one at once.
func slot_for(worm: Worm) -> Vector3:
	if not _slots.has(worm):
		enter(worm)
		_share()
	return _slots[worm]


## Places at equal angles around the target; the closest Worm-place pair is matched first.
## The ring turns with the first Worm, so places do not jump around between updates.
func _share() -> void:
	var target := swarm.target
	if target == null or not is_instance_valid(target) or _slots.is_empty():
		return
	var ws: Array = _slots.keys()
	var centre := target.global_position
	var first: Worm = ws[0]
	var start := atan2(first.global_position.x - centre.x, first.global_position.z - centre.z)
	var places: Array[Vector3] = []
	for i in ws.size():
		var angle := start + TAU * i / ws.size()
		places.append(swarm.on_map(centre + Vector3(sin(angle), 0.0, cos(angle)) * swarm.surround_radius))
	var pairs: Array = []
	for w: Worm in ws:
		for p in places.size():
			pairs.append([w.global_position.distance_squared_to(places[p]), w, p])
	pairs.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var placed := {}
	var taken := {}
	for pair in pairs:
		if not placed.has(pair[1]) and not taken.has(pair[2]):
			_slots[pair[1]] = places[pair[2]]
			placed[pair[1]] = true
			taken[pair[2]] = true
	if swarm.shows_debug():
		if _debug == null:
			_debug = SwarmDebug.new()
			add_child(_debug)
		_debug.show_places(places)


## True if this Worm may bite now (it keeps the turn until release_attack).
func try_take_attack(worm: Worm) -> bool:
	if _attackers.has(worm):
		return true
	if _attackers.size() >= swarm.max_attackers or _gap_left > 0.0:
		return false
	_attackers.append(worm)
	return true


func release_attack(worm: Worm) -> void:
	if _attackers.has(worm):
		_attackers.erase(worm)
		_gap_left = swarm.attack_gap


func attackers() -> int:
	return _attackers.size()
