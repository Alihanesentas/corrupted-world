extends SceneTree
## Headless test for level-gated finishers (7.4) in the progression practice scene.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_combo_unlocks.gd
## Record actual attack starts, including any unwanted replacement hit.

const SCENE_PATH := "res://progression/progression_test.tscn"
const TRACKER_PATH := "res://progression/level_combo_tracker.gd"
const BLADE := [&"blade_slash", &"blade_return", &"blade_dash"]
const CABLE := [&"cable_lash", &"cable_return", &"cable_spear_dash"]
const BLADE_END := &"blade_spin_finisher"
const CABLE_END := &"cable_storm_finisher"
const EXPECTED_CHECKS := 21

var failures: int = 0
var checks: int = 0
var hits: Array[StringName] = []
var progression: Node
var player: CharacterBody3D
var combat: Node
var inventory: CanvasLayer
var combos: VBoxContainer
var start: Transform3D


func _init() -> void:
	_run.call_deferred()


func _check(label: String, ok: bool) -> void:
	checks += 1
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failures += 1


func _frames(count: int) -> void:
	for i in count:
		await physics_frame


func _press(action: StringName) -> void:
	for down: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = down
		root.push_input(event)
	await _frames(5)


func _click(button: MouseButton, pos: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = pos
	motion.global_position = pos
	Input.parse_input_event(motion)
	Input.flush_buffered_events()
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = button
		event.position = pos
		event.global_position = pos
		event.pressed = down
		event.button_mask = (1 << (button - 1)) if down else 0
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		if down:
			await _frames(3)


func _sequence(buttons: String, expected: Array, extra_left: bool = false) -> void:
	# Return to the same patch of floor after each forward dash.
	player.global_transform = start
	player.velocity = Vector3.ZERO
	await _frames(6)
	hits.clear()
	var aim := Vector2(760, 290)
	for i in buttons.length():
		if extra_left and i == 3:
			# Queue a legal fourth hit, then replace it before the third swing ends.
			await _click(MOUSE_BUTTON_LEFT, aim)
			await _frames(4)
		await _click(MOUSE_BUTTON_LEFT if buttons[i] == "L" else MOUSE_BUTTON_RIGHT, aim)
		for frame in 65:
			if hits.size() > i:
				break
			await physics_frame
		# Queue the next press after the hit's active_start.
		await _frames(17)
	await _frames(65)
	var suffix: String = " with extra left" if extra_left else ""
	_check("LV%d %s%s: %s" % [progression.level, buttons, suffix, str(hits)], hits == expected)


func _tab(level: int, swapped: bool = false) -> void:
	await _press(&"open_progression")
	var cable: String = combos.get_node("ToCable").text
	var blade: String = combos.get_node("ToBlade").text
	var left := "LMB LMB LMB RMB"
	var right := "RMB RMB RMB LMB"
	_check("Tab LV%d: %s / %s" % [level, cable, blade],
		combos.is_visible_in_tree() and progression.level == level
		and cable.contains(right if swapped else left) and blade.contains(left if swapped else right)
		and cable.ends_with("UNLOCKED" if level >= 2 else "LOCKED · LV 2")
		and blade.ends_with("UNLOCKED" if level >= 3 else "LOCKED · LV 3"))
	await _press(&"open_progression")


func _equip_left(weapon: String, left: StringName, right: StringName) -> void:
	await _press(&"inventory")
	var opened: bool = inventory.visible and paused
	for row: Button in inventory.get_node("%Rows").get_children():
		if row.text.ends_with(weapon):
			await _click(MOUSE_BUTTON_LEFT, row.get_global_rect().get_center())
			break
	await _press(&"inventory")
	_check("Inventory: equip %s on the left" % weapon, opened and not paused
		and combat.left_weapon.id == left and combat.right_weapon.id == right)


func _run() -> void:
	root.size = Vector2i(1280, 720)
	progression = root.get_node("Progression")
	var scene: Node = (load(SCENE_PATH) as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	await _frames(25)
	player = scene.get_node("Player")
	start = player.global_transform
	combat = player.combat
	inventory = scene.get_node("InventoryScreen")
	combos = progression.get_node("ProgressionScreen").get_node("%Combos")
	combat.attack_started.connect(func(hit: Resource) -> void: hits.append(hit.id))
	_check("PlayerCombat uses LevelComboTracker", combat.tracker.get_script() == load(TRACKER_PATH))
	await _tab(1)
	await _sequence("LLLR", BLADE)
	await _sequence("RRRL", CABLE)
	await _sequence("LLLL", BLADE + [BLADE_END])
	await _sequence("LLLR", BLADE, true)

	progression.add_xp(progression.xp_to_next())
	await _tab(2)
	await _sequence("LLLR", BLADE + [CABLE_END])
	await _sequence("RRRL", CABLE)
	await _equip_left("Data Cable", &"data_cable", &"kill_blade")
	await _tab(2, true)
	await _sequence("RRRL", BLADE + [CABLE_END])
	await _sequence("LLLR", CABLE)
	await _equip_left("Kill Blade", &"kill_blade", &"data_cable")

	progression.add_xp(progression.xp_to_next())
	await _tab(3)
	await _sequence("RRRL", CABLE + [BLADE_END])
	player.health.kill()
	_check("Player died", player.health.is_dead())
	var deadline: int = Time.get_ticks_msec() + 6000
	while player.health.is_dead() and Time.get_ticks_msec() < deadline:
		await physics_frame
	_check("Respawn keeps LV3", not player.health.is_dead() and progression.level == 3)
	await _tab(3)
	await _sequence("LLLR", BLADE + [CABLE_END])
	await _sequence("RRRL", CABLE + [BLADE_END])

	_check("All %d gameplay checks ran (got %d)" % [EXPECTED_CHECKS, checks], checks == EXPECTED_CHECKS)
	print("RESULT: ", "OK" if failures == 0 else "%d FAILED" % failures)
	quit(1 if failures > 0 else 0)
