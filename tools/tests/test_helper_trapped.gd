extends SceneTree
## Headless test for the Helper's rescue (6.2, x 15 Dec) on the real map with a stand-in player
## and two stand-in enemies next to a Helper that starts trapped. Checks: it starts Trapped and
## calls for help; it stays put while the player is away; it cannot be freed while an enemy
## near it lives; once both are dead the [E] Free spot turns on; using it makes it join
## (joined signal) and follow; the spot is off afterwards.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_helper_trapped.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

## Every _check below; fewer means a script error skipped some.
const EXPECTED_CHECKS := 9

## Loaded at run time: they name autoloads (Events), which do not exist yet when this
## script is compiled (architecture.md, tests).
var failures := 0
var checks := 0
var hub: Vector3
var player: CharacterBody3D
var helper: CharacterBody3D
var enemies: Array[CharacterBody3D] = []


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var world: Node3D = load("res://world/world.tscn").instantiate()
	root.add_child(world)
	root.add_child(load("res://world/navigation/world_navigation.tscn").instantiate())
	hub = (world.get_node("Navigation/Hub") as Node3D).global_position
	player = CharacterBody3D.new()
	player.add_to_group("player")
	player.collision_layer = 2
	root.add_child(player)
	player.global_position = hub + Vector3(6, 0.1, -6)
	helper = load("res://npcs/helper/helper.tscn").instantiate()
	helper.starts_trapped = true
	root.add_child(helper)
	helper.global_position = hub + Vector3(6, 0.1, 2)
	for side in [-1.0, 1.0]:
		enemies.append(_make_enemy(helper.global_position + Vector3(4.0 * side, 0, 0)))
	await _wait(1.0)
	await _test_trapped()
	await _test_freed()
	_check("all %d checks ran (got %d)" % [EXPECTED_CHECKS, checks], checks == EXPECTED_CHECKS)
	print("RESULT: ", "OK" if failures == 0 else "%d FAILED" % failures)
	quit(1 if failures > 0 else 0)


func _test_trapped() -> void:
	_check("starts Trapped", _state() == &"Trapped")
	_check("calls for help", helper.guide_label.visible and helper.guide_label.text == "[ HELP ]")
	var start := helper.global_position
	player.global_position = hub + Vector3(-6, 0.1, -6)
	await _wait(2.0)
	_check("stays put while trapped", helper.global_position.distance_to(start) < 0.3)
	_check("enemies alive: cannot be freed",
			not helper.join_interact.enabled and not helper.join_interact.interact(player))
	enemies[0].get_node("HealthComponent").kill()
	await _wait(0.5)
	_check("one enemy left: still cannot be freed", not helper.join_interact.enabled)


func _test_freed() -> void:
	enemies[1].get_node("HealthComponent").kill()
	await _wait(0.5)
	_check("area clear: [E] Free is on, no HELP label",
			helper.join_interact.enabled and not helper.guide_label.visible)
	var joined: Array[bool] = []
	helper.joined.connect(func() -> void: joined.append(true))
	player.global_position = helper.global_position + Vector3(0, 0, -1.5)
	var used: bool = helper.join_interact.interact(player)
	await _wait(0.2)
	_check("freed: joined and Follow", used and joined == [true] and _state() == &"Follow")
	_check("the Free spot is off after joining", not helper.join_interact.enabled)
	player.global_position = hub + Vector3(-6, 0.1, 2)
	var start := helper.global_position
	await _wait(2.0)
	_check("follows the player after joining", helper.global_position.distance_to(start) > 2.0)


func _state() -> StringName:
	return helper.state_machine.get_current_name()


func _make_enemy(at: Vector3) -> CharacterBody3D:
	var enemy := CharacterBody3D.new()
	enemy.add_to_group("enemy")
	enemy.collision_layer = 4
	var shape := CollisionShape3D.new()
	shape.shape = CapsuleShape3D.new()
	shape.position.y = 0.9
	enemy.add_child(shape)
	var health: Node = load("res://components/health_component.gd").new()
	health.name = "HealthComponent"
	enemy.add_child(health)
	root.add_child(enemy)
	enemy.global_position = at
	return enemy


func _check(label: String, ok: bool) -> void:
	checks += 1
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failures += 1


func _wait(seconds: float) -> void:
	await create_timer(seconds, true, true).timeout
