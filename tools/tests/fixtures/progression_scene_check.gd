extends Node
## Fixture for test_progression.gd: runs as the MAIN scene of its own Godot process, the way
## F6 starts progression_test.tscn. Then the autoloads and the scene enter the tree in the
## same pass, before any _ready (the case a scene loaded later never shows).
## Spends points with the scene's debug actions and checks the player's own values.
## Prints "SCENE PASS/FAIL ..." lines and "SCENE_DONE failures=N", exits 1 on a failure.

var failures := 0


func _check(name: String, ok: bool) -> void:
	print(("SCENE PASS " if ok else "SCENE FAIL ") + name)
	if not ok:
		failures += 1


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _tap(action: StringName) -> void:
	for pressed: bool in [true, false]:
		var ev := InputEventAction.new()
		ev.action = action
		ev.pressed = pressed
		Input.parse_input_event(ev)
		Input.flush_buffered_events()


func _ready() -> void:
	await _frames(30)
	var player: Node = $ProgressionTest/Player
	var dummy: Node = $ProgressionTest/Dummy
	_check("player has a PlayerStatLink", player.has_node(^"PlayerStatLink"))
	var links := player.get_children().filter(func(c: Node) -> bool: return c is PlayerStatLink)
	_check("only one link (got %d)" % links.size(), links.size() == 1)

	_tap(&"debug_add_xp")  # 50 XP: level 2, one point
	_tap(&"debug_spend_integrity")
	await _frames(2)
	_check("INT 1 -> player max HP 110 (got %d/%d)" % [player.health.current_hp, player.health.max_hp],
		Progression.stats.integrity == 1 and player.health.max_hp == 110 and player.health.current_hp == 110)

	Progression.add_xp(75)
	_tap(&"debug_spend_clock")
	await _frames(2)
	_check("CLK 1 -> player 4.725 m/s (got %.3f)" % player.max_speed,
		Progression.stats.clock == 1 and is_equal_approx(player.max_speed, 4.725))

	Progression.add_xp(100)
	_tap(&"debug_spend_power")
	# The hit turns to the mouse aim: put the dummy there. Blade slash 12 x 1.08 = 12.96 -> 13.
	dummy.global_position = player.global_position + player.combat.aim_direction() * 1.5
	await _frames(10)
	var hits_before: int = dummy.hits
	_tap(&"attack_light")
	await _frames(20)
	_check("POW 1 -> blade hit 13 (got %d, hits %d)" % [dummy.last_damage, dummy.hits - hits_before],
		Progression.stats.power == 1 and dummy.hits == hits_before + 1 and dummy.last_damage == 13)

	_tap(&"debug_kill")
	var start := Time.get_ticks_msec()
	while not player.health.is_dead() and Time.get_ticks_msec() - start < 1000:
		await get_tree().physics_frame
	while player.health.is_dead() and Time.get_ticks_msec() - start < 7000:
		await get_tree().physics_frame
	_check("after respawn 110/110 (got %d/%d)" % [player.health.current_hp, player.health.max_hp],
		player.health.current_hp == 110 and player.health.max_hp == 110)

	print("SCENE_DONE failures=%d" % failures)
	get_tree().quit(1 if failures > 0 else 0)
