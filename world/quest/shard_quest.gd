class_name ShardQuest
extends RefCounted
## An expert's region task (x 19 Dec 2026, decisions 1a, 2a): three data shards on the region's
## BugSpawn markers nearest the expert, each guarded by one Bug. Every pickup sends
## Events.shard_collected with its log line; the last one finishes the quest, and the expert
## hands over its command clue card.

signal finished

var region_id: StringName
var shards: Array[QuestShard] = []
var bugs: Array[Node3D] = []
var count: int = 0
var total: int = 0


## Puts one shard per line (and a Bug beside it) at the markers nearest `near`. With no markers
## the shards circle `near` at 6 m, so a region without markers still gets its task.
func start(region: StringName, lines: PackedStringArray, near: Node3D, markers: Node,
		bug_scene: PackedScene) -> void:
	region_id = region
	total = lines.size()
	var spots := _spots(near, markers)
	var parent: Node = markers.get_parent() if markers else near.get_parent()
	for i in total:
		var shard := QuestShard.new()
		shard.line = lines[i]
		shard.name = "QuestShard%d" % (i + 1)
		parent.add_child(shard)
		shard.global_position = spots[i] if i < spots.size() \
			else near.global_position + Vector3(6, 0, 0).rotated(Vector3.UP, TAU * i / total)
		shard.collected.connect(_on_collected)
		shards.append(shard)
		if bug_scene:
			var bug := bug_scene.instantiate() as Node3D
			parent.add_child(bug)
			bug.global_position = shard.global_position + Vector3(1.5, 0, 0)
			bugs.append(bug)


func is_done() -> bool:
	return total > 0 and count >= total


## The nearest shard still lying around (the objective arrow points at it), or null.
func next_shard(from: Vector3) -> QuestShard:
	var best: QuestShard = null
	for s in shards:
		if is_instance_valid(s) and not s.is_queued_for_deletion() and (best == null
				or s.global_position.distance_squared_to(from)
				< best.global_position.distance_squared_to(from)):
			best = s
	return best


func _on_collected(shard: QuestShard) -> void:
	count += 1
	Events.shard_collected.emit(region_id, count, total, shard.line)
	if count >= total:
		finished.emit()


static func _spots(near: Node3D, markers: Node) -> Array[Vector3]:
	var out: Array[Vector3] = []
	if markers == null:
		return out
	var found: Array[Marker3D] = []
	for child in markers.get_children():
		if child is Marker3D and String(child.name).begins_with("BugSpawn"):
			found.append(child)
	var from := near.global_position
	found.sort_custom(func(a: Marker3D, b: Marker3D) -> bool:
		return a.global_position.distance_squared_to(from) \
			< b.global_position.distance_squared_to(from))
	for m in found:
		out.append(m.global_position)
	return out
