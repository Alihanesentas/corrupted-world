extends Node
## Count only this attack's enemies, including the reinforcements still to arrive.

signal changed

const BUG := preload("res://enemies/bug/bug.tscn")
const WORM := preload("res://enemies/worm/worm.tscn")
const BUG_SITES := [^"Markers/GpuBugNW", ^"Markers/GpuBugSW"]
const WORM_SITES := [^"Markers/GpuWormsNE", ^"Markers/GpuWormsSE"]
const WORMS := 3
const TOTAL := 2 * (1 + WORMS)

@export var wave_delay: float = 2.0
var remaining: int = TOTAL
var _room: Node3D


func start(room: Node3D) -> void:
	if _room != null:
		return
	_room = room
	_spawn(0)


func _spawn(index: int) -> void:
	var enemies := _room.get_node(^"Enemies") as Node3D
	var bug_site := _room.get_node(BUG_SITES[index]) as Marker3D
	var worm_site := _room.get_node(WORM_SITES[index]) as Marker3D
	var bug := BUG.instantiate() as Bug
	bug.name = "GpuBug%d" % (index + 1)
	bug.position = enemies.to_local(bug_site.global_position)
	enemies.add_child(bug)
	bug.health.died.connect(_on_killed, CONNECT_ONE_SHOT)
	var swarm := WormSwarm.new()
	swarm.name = "GpuSwarm%d" % (index + 1)
	swarm.position = enemies.to_local(worm_site.global_position)
	enemies.add_child(swarm)
	for i in WORMS:
		var worm := WORM.instantiate() as Worm
		worm.name = "GpuWorm%d" % (i + 1)
		worm.position = Vector3.RIGHT.rotated(Vector3.UP, TAU * i / WORMS) * swarm.member_spacing
		swarm.add_child(worm)
		worm.health.died.connect(_on_killed, CONNECT_ONE_SHOT)
	# StateMachine enters its initial state deferred. Alert the whole group after that.
	_attack.call_deferred(bug, swarm)


func _attack(bug: Bug, swarm: WormSwarm) -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	if not is_instance_valid(player):
		return
	if not bug.health.is_dead():
		bug.perception.target = player
		bug.perception.last_seen_position = player.global_position
		bug.state_machine.transition_to(&"Chase")
	for child in swarm.get_children():
		if child is Worm:
			child.perception.target = player
	swarm.alert(player.global_position, player)


func _on_killed() -> void:
	remaining -= 1
	changed.emit()
	if remaining == 1 + WORMS:
		get_tree().create_timer(wave_delay, false).timeout.connect(_spawn.bind(1), CONNECT_ONE_SHOT)
