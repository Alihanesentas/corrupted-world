extends SceneTree
## Headless test for the Core arena and the finale (9.4) and the antivirus terminal (9.3) in the
## real world: walking in starts the fight and shuts the gate; the terminal works once per
## attempt and only with the signature and something learned; the player's death resets the
## fight and opens the gate; the boss's death plays the finale (slow motion, shatter, heart
## calms) and ends in Events.boss_defeated → GameState VICTORY.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_boss_arena.gd
## Arena classes are used untyped: they need the autoloads to compile.
## Prints PASS/FAIL per check and exits with 1 if anything failed.

const WORLD_PATH := "res://world/world.tscn"
const NAV := preload("res://world/navigation/world_navigation.tscn")
const CORE := "Navigation/Core"
## Every _check below; fewer means a script error skipped some.
const EXPECTED_CHECKS := 26

var failures := 0
var checks := 0
var world: Node3D
var map: RID
var player: CharacterBody3D
var arena: Node3D
var boss: Node3D
var terminal: Node
var defeated_count := 0


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	world = (load(WORLD_PATH) as PackedScene).instantiate() as Node3D
	root.add_child(world)
	var nav := NAV.instantiate() as Node3D
	root.add_child(nav)
	map = (nav.get_node("Main") as NavigationRegion3D).get_navigation_map()
	arena = world.get_node(CORE + "/Arena")
	boss = world.get_node(CORE + "/VirusBoss")
	terminal = arena.terminal
	get_root().get_node("Events").boss_defeated.connect(func() -> void: defeated_count += 1)
	_make_player(_core_pos(Vector3(0, 0, -19)))
	await _settle()

	await _test_start()
	await _test_terminal()
	await _test_reset()
	await _test_finale()

	Engine.time_scale = 1.0
	_check("all %d checks ran (got %d)" % [EXPECTED_CHECKS, checks], checks == EXPECTED_CHECKS)
	print("RESULT: ", "OK" if failures == 0 else "%d FAILED" % failures)
	quit(1 if failures > 0 else 0)


func _check(label: String, ok: bool) -> void:
	checks += 1
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failures += 1


func _test_start() -> void:
	var gate: Node3D = arena.gate
	_check("arena waits at load", arena.phase == 0)
	_check("gate starts open (under the floor)", not gate.is_closed() and gate.position.y < 0.0)
	_check("boss sleeps", boss.state_machine.get_current_name() == &"Dormant")
	_check("terminal offers nothing before the fight", not terminal.interactable.enabled)
	await _walk_to(Vector3(0, 0, -8))
	_check("walking in starts the fight", arena.phase == 1 and boss.fight_active)
	await _wait_real(0.9)
	_check("gate is up and shut", gate.is_closed() and absf(gate.position.y - 2.0) < 0.05)
	_check("boss left Dormant", boss.state_machine.get_current_name() != &"Dormant")


func _test_terminal() -> void:
	terminal.debug_has_signature = false
	for i in 8:
		boss.habits.note_weapon(&"data_cable")
	_check("boss learned CABLE", boss.habits.learned_weapon == &"data_cable")
	_check("no signature: terminal stays off", not terminal.can_use() and not terminal.interactable.enabled)
	terminal.debug_has_signature = true
	terminal._refresh()
	_check("signature + something learned: terminal on", terminal.interactable.enabled)
	terminal.interactable.interact(player)
	_check("antivirus wipes what was learned", boss.habits.learned_weapon.is_empty())
	_check("terminal spent for this attempt", terminal.is_spent() and not terminal.interactable.enabled)
	for i in 8:
		boss.habits.note_weapon(&"kill_blade")
	_check("relearning does not re-arm it", boss.habits.learned_weapon == &"kill_blade" and not terminal.can_use())


func _test_reset() -> void:
	boss.health.take_damage(150)
	get_root().get_node("Events").player_died.emit()
	_check("player death resets the arena", arena.phase == 0)
	_check("boss back to sleep with full HP",
		boss.state_machine.get_current_name() == &"Dormant" and boss.health.current_hp == boss.health.max_hp)
	_check("boss forgot what it learned", boss.habits.learned_weapon.is_empty())
	await _wait_real(0.9)
	_check("gate sank again", not arena.gate.is_closed() and arena.gate.position.y < 0.0)
	await _walk_to(Vector3(0, 0, -19))
	await _walk_to(Vector3(0, 0, -8))
	_check("walking in again restarts the fight", arena.phase == 1 and arena.gate.is_closed())
	_check("terminal re-armed (not spent)", not terminal.is_spent())


func _test_finale() -> void:
	var heart: Node3D = arena.heart
	boss.health.kill()
	await _frames(3)
	_check("boss death starts the finale", arena.phase == 2)
	_check("slow motion during the finale", Engine.time_scale < 0.5)
	_check("boss body breaks apart", not boss.model.visible and _has_shatter())
	_check("Victory not before the finale ends", defeated_count == 0)
	await _wait_real(3.3)
	_check("Events.boss_defeated after the finale", defeated_count == 1 and arena.phase == 3)
	var game_state := get_root().get_node("GameState")
	_check("GameState went to VICTORY", game_state.current == game_state.Phase.VICTORY)
	_check("Core heart is calm", heart.is_restored())


func _has_shatter() -> bool:
	for child in get_root().get_children():
		if child.get_class() == "Node3D" and child.get_script() != null \
				and (child.get_script() as Script).get_global_name() == &"GlyphShatter":
			return true
	return false


func _core_pos(local: Vector3) -> Vector3:
	return (world.get_node(CORE) as Node3D).global_transform * local


## Teleports the stand-in and lets the physics see it (body_entered / exited).
func _walk_to(local: Vector3) -> void:
	player.global_position = _core_pos(local)
	await _frames(4)


func _make_player(at: Vector3) -> void:
	player = CharacterBody3D.new()
	player.add_to_group("player")
	player.collision_layer = 2
	player.collision_mask = 1
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 1.8
	var shape := CollisionShape3D.new()
	shape.shape = capsule
	shape.position.y = 0.9
	player.add_child(shape)
	root.add_child(player)
	player.global_position = at


func _settle() -> void:
	var it := NavigationServer3D.map_get_iteration_id(map)
	var frames := 0
	while NavigationServer3D.map_get_iteration_id(map) == it and frames < 600:
		await physics_frame
		frames += 1
	await _frames(30)


func _wait_real(seconds: float) -> void:
	await create_timer(seconds, true, false, true).timeout


func _frames(count: int) -> void:
	for i in count:
		await physics_frame
