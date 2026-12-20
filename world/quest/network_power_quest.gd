extends ShardQuest
## Fixed ground-floor sites keep guards away from the bridges and the PC.

const Part := preload("res://world/quest/network_power_part.gd")
const BUG := preload("res://enemies/bug/bug.tscn")
const WORM := preload("res://enemies/worm/worm.tscn")
const SITES := [&"PowerFuse", &"VoltageRegulator", &"PowerAdapter"]
var _guards: Array[Node3D] = []


## Despawn only this task's actors and patrol posts, without dealing damage or granting XP.
func remove_guards() -> void:
	for guard in _guards:
		if is_instance_valid(guard):
			guard.queue_free()
	_guards.clear()
	bugs.clear()


func place(markers: Node, lines: PackedStringArray) -> void:
	region_id = &"network"
	total = SITES.size()
	var enemies := markers.get_node(^"../Enemies") as Node3D
	for i in total:
		var site := markers.get_node(NodePath(SITES[i])) as Marker3D
		var part := Part.new()
		part.name = "QuestShard%d" % (i + 1)
		part.kind = i
		part.line = lines[i]
		part.collected.connect(_on_collected)
		shards.append(part)
		site.add_child(part)
		var center := enemies.to_local(site.global_position)
		if i == 1:
			_swarm(enemies, center)
		else:
			_patrol(enemies, center, 1 if i == 0 else 2)


func _patrol(parent: Node3D, center: Vector3, number: int) -> void:
	var bug := BUG.instantiate() as Bug
	bug.name = "NetworkBug%d" % number
	for side in [-1, 1]:
		var post := Marker3D.new()
		post.name = "%sGuard%d" % [bug.name, side]
		post.position = center + Vector3(-1.3, 0, 1.6 * side)
		parent.add_child(post)
		_guards.append(post)
		bug.patrol_points.append(post)
	bug.position = bug.patrol_points[0].position
	parent.add_child(bug)
	_guards.append(bug)
	bugs.append(bug)


func _swarm(parent: Node3D, center: Vector3) -> void:
	var swarm := WormSwarm.new()
	swarm.name = "WormSwarm1"
	swarm.position = center
	swarm.wander_radius = 1.6
	parent.add_child(swarm)
	_guards.append(swarm)
	for i in 4:
		var worm := WORM.instantiate() as Worm
		worm.name = "NetworkWorm%d" % (i + 1)
		worm.position = Vector3.RIGHT.rotated(Vector3.UP, i * PI / 2.0) * swarm.member_spacing
		swarm.add_child(worm)
