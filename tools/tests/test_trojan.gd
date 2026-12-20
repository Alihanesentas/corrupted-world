extends SceneTree
## Exercise the five independent ambushes and the real Trojan state machine.

const REGIONS := ["Memory", "Network", "Quarantine", "DeadLink", "RecycleBin"]
const EXPECTED := 5 * 5 + 10

var checks: int = 0
var failures: int = 0
var world: Node
var player: CharacterBody3D
var states: Array[StringName] = []
var ticks: Array[int] = []
var locks: Array[Node] = []


func _init() -> void:
	_run.call_deferred()


func _check(label: String, ok: bool) -> void:
	checks += 1
	if not ok:
		failures += 1
	print(("PASS " if ok else "FAIL ") + label)


func _frames(count: int) -> void:
	for i in count:
		await physics_frame


func _run() -> void:
	world = (load("res://world/world.tscn") as PackedScene).instantiate()
	root.add_child(world)
	root.add_child((load("res://world/navigation/world_navigation.tscn") as PackedScene).instantiate())
	locks.append(world.get_node("Navigation/Quarantine/Interactions/ShortcutDoor/Lock"))
	locks.append(world.get_node("Navigation/RecycleBin/Interactions/CorridorExitDoor/Lock"))
	player = CharacterBody3D.new()
	player.collision_layer = 2
	player.collision_mask = 0
	var shape := CollisionShape3D.new()
	shape.shape = CapsuleShape3D.new()
	shape.position.y = 1.0
	player.add_child(shape)
	root.add_child(player)
	await _frames(8)
	for i in REGIONS.size():
		await _trap(REGIONS[i], i)
	print("%d/%d passed, %d expected" % [checks - failures, checks, EXPECTED])
	quit(0 if failures == 0 and checks == EXPECTED else 1)


func _count() -> int:
	var count := 0
	for enemy in get_nodes_in_group(&"enemy"):
		if enemy.scene_file_path == "res://enemies/trojan/trojan.tscn":
			count += 1
	return count


func _trap(region: String, before: int) -> void:
	var room := world.get_node("Navigation/" + region)
	if region == "Network":
		var expert = load("res://npcs/expert/network_expert.tscn").instantiate()
		root.add_child(expert)
		expert.restore(true, 0)
		expert.hunt.start(room)
	var recycle := region == "RecycleBin"
	var holder := room.get_node("Interactions" if recycle else region + "TrojanTrap")
	var spawner := holder.get_node("TrojanSpawner") if recycle else holder
	var trigger: Node = holder.get_node("TrojanTrigger")
	var fake: Node3D = holder.get_node("FakeFile")
	var at := fake.global_position
	_check(region + " disguised", fake.visible and not trigger.is_triggered() and _count() == before)
	if recycle:
		spawner.child_entered_tree.connect(_watch, CONNECT_ONE_SHOT)
	player.global_position = at + Vector3.LEFT * 1.2
	await _frames(8)
	var enemy := spawner.get_node_or_null("Trojan" if recycle else region + "Trojan")
	_check(region + " one local spawn", enemy != null and _count() == before + 1)
	_check(region + " file consumed", trigger.is_triggered() and not fake.visible and not fake.interactable.enabled)
	_check(region + " no quest credit", fake.lock == null and locks[0].collected == 0 and locks[1].collected == 0)
	player.global_position = Vector3.ZERO
	await _frames(5)
	player.global_position = at + Vector3.LEFT * 1.2
	await _frames(5)
	_check(region + " no repeat", _count() == before + 1 and enemy != null and enemy.home.is_equal_approx(at))
	if recycle and enemy != null:
		await _combat(enemy)


func _watch(enemy: Node) -> void:
	enemy.get_node("StateMachine").state_changed.connect(_record)
	enemy.get_node("Perception").target = player


func _record(_from: StringName, to: StringName) -> void:
	states.append(to)
	ticks.append(Engine.get_physics_frames())


func _combat(enemy: Node) -> void:
	# Deeper regions add StatBlock points (RegionDifficulty, x 18 Dec 2026); Memory adds none.
	var bonus: Vector3i = RegionDifficulty.bonus_for(enemy)
	var damage: int = 15 if bonus.y == 0 else enemy.data.stats.scale_damage(15)
	_check("health and damage", enemy.health.max_hp == 70 + 10 * bonus.x and enemy.hitbox.damage == damage)
	_check("speed and reach", is_equal_approx(enemy.data.chase_speed_scaled(), 4.0 * (1.0 + 0.05 * bonus.z)) and enemy.data.attack.reach == 1.5)
	_check("timing", enemy.attack_cooldown == 1.5 and is_equal_approx(enemy.reveal_time, 0.8))
	_check("takedown", enemy.get_node("TakedownTarget").threshold == 0.25)
	for i in 120:
		if states.has(&"Attack"):
			break
		await physics_frame
	_check("ambush sequence", states.slice(0, 4) == [&"Disguised", &"Reveal", &"Chase", &"Attack"])
	_check("full reveal", ticks.size() >= 4 and ticks[3] - ticks[1] >= 0.8 * Engine.physics_ticks_per_second)
	player.global_position = Vector3.ZERO
	await _frames(120)
	_check("lost target", enemy.state_machine.get_current_name() == &"Return")
	_check("guards home openly", enemy.global_position.distance_to(enemy.home) < 0.7 and enemy.core.scale.x > 0.99)
	var hit: Node = load("res://components/hitbox.gd").new()
	root.add_child(hit)
	enemy.hurtbox.hit.emit(hit)
	_check("hit reaction", enemy.state_machine.get_current_name() == &"Hit")
	enemy.health.kill()
	_check("death", enemy.state_machine.get_current_name() == &"Dead")
