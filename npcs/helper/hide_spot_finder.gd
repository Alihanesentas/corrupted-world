class_name HideSpotFinder
extends Node3D
## Picks where the Helper hides (6.2, x 15 Dec): tries points around it, keeps the ones on the
## walk map it can reach, and scores them: far from the enemies, out of their sight, a short
## run, not past an enemy. A HideSpot marker (group "hide_spot") nearby gets a bonus.
## Runs only when asked (on entering Hide and on a re-check), never every frame.

const HIDE_SPOT_GROUP := &"hide_spot"

@export_group("Candidates")
## Directions tried around the Helper.
@export var directions: int = 12
## Distances tried along each direction, in metres.
@export var distances: Array[float] = [6.0, 10.0]
## HideSpot markers farther than this are not considered.
@export var marker_range: float = 15.0
## A candidate whose nearest walk-map point is farther than this is off the map.
@export var max_snap: float = 1.0

@export_group("Score")
## Points per metre between the spot and the nearest enemy.
@export var distance_weight: float = 1.0
## Bonus when no seen enemy has line of sight to the spot.
@export var hidden_bonus: float = 8.0
## Bonus for a HideSpot marker.
@export var marker_bonus: float = 4.0
## Points lost per metre of path to the spot.
@export var path_weight: float = 0.35
## A spot nearer than this to an enemy is still in danger (ThreatSense.danger_radius, 6 m).
@export var safe_distance: float = 6.0
## Penalty for a spot within safe_distance of an enemy, even if out of its sight.
@export var too_close_penalty: float = 10.0
## Penalty for spots that lie toward the nearest enemy (the run would pass it).
@export var toward_enemy_penalty: float = 10.0
## What blocks sight: only the static world.
@export_flags_3d_physics var blocking_mask: int = 1
## Height of the eyes on both ends of a sight check.
@export var eye_height: float = 0.8

## Score of the last pick (for the debug view and tests).
var last_score: float = -INF


## Best place to hide from threats, starting at from. Returns from if nothing is better.
func find(from: Vector3, threats: Array[Node3D]) -> Vector3:
	var map := get_world_3d().navigation_map
	var best := from
	last_score = -INF
	for candidate in _candidates(from):
		var spot := NavigationServer3D.map_get_closest_point(map, candidate.point)
		if spot.distance_to(candidate.point) > max_snap:
			continue
		var path := NavigationServer3D.map_get_path(map, from, spot, true)
		if path.is_empty() or path[path.size() - 1].distance_to(spot) > max_snap:
			continue
		var score := _score(from, spot, _length(path), threats) + (marker_bonus if candidate.marker else 0.0)
		if score > last_score:
			last_score = score
			best = spot
	return best


## True if no threat can see the point (eye to eye, walls only).
func is_hidden(point: Vector3, threats: Array[Node3D]) -> bool:
	var space := get_world_3d().direct_space_state
	for threat in threats:
		var query := PhysicsRayQueryParameters3D.create(
			threat.global_position + Vector3.UP * eye_height, point + Vector3.UP * eye_height, blocking_mask)
		if space.intersect_ray(query).is_empty():
			return false
	return true


func _score(from: Vector3, spot: Vector3, path_length: float, threats: Array[Node3D]) -> float:
	var score := -path_weight * path_length
	if threats.is_empty():
		return score
	var nearest := INF
	for threat in threats:
		nearest = minf(nearest, _flat(spot - threat.global_position).length())
	score += distance_weight * nearest
	if nearest < safe_distance:
		score -= too_close_penalty
	if is_hidden(spot, threats):
		score += hidden_bonus
	var to_spot := _flat(spot - from).normalized()
	var to_enemy := _flat(threats[0].global_position - from).normalized()
	if to_spot.dot(to_enemy) > 0.3:
		score -= toward_enemy_penalty
	return score


## Points around from, plus HideSpot markers in range. Each: {point, marker}.
func _candidates(from: Vector3) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for i in directions:
		var angle := TAU * i / directions
		var dir := Vector3(sin(angle), 0.0, cos(angle))
		for d in distances:
			result.append({point = from + dir * d, marker = false})
	for node in get_tree().get_nodes_in_group(HIDE_SPOT_GROUP):
		var marker := node as Node3D
		if marker and marker.global_position.distance_to(from) <= marker_range:
			result.append({point = marker.global_position, marker = true})
	return result


func _length(path: PackedVector3Array) -> float:
	var total := 0.0
	for i in range(1, path.size()):
		total += path[i - 1].distance_to(path[i])
	return total


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)
