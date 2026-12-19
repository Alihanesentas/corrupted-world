extends SceneTree
## Headless test for character growth (x 19 Dec 2026, decisions all a): a perk pick every 2
## levels offering the next perk of each stat branch, level 10 as the cap, Clock speeding up
## hits, Power and Kill Switch opening takedowns earlier, each perk's effect on a real player,
## the level glow and blade trail growing with the level, picking on the Tab screen and the
## HUD hint.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_perks.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

const EXPECTED_CHECKS := 17

var failures := 0
var checks := 0
## Untyped: autoloads do not exist when this compiles.
var prog
var events


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	prog = root.get_node("Progression")
	events = root.get_node("Events")
	prog.reset()
	_test_book()
	_test_cap()
	await _test_player()
	await _test_screen()
	_check("all %d checks ran (got %d)" % [EXPECTED_CHECKS, checks + 1], checks + 1 == EXPECTED_CHECKS)
	print("RESULT: ", "OK" if failures == 0 else "%d FAILED" % failures)
	quit(1 if failures > 0 else 0)


func _test_book() -> void:
	PerkBook.clear()
	_check("picks owed: none at LV 1, one at LV 2, five at LV 10",
		PerkBook.picks_owed(1) == 0 and PerkBook.picks_owed(2) == 1 and PerkBook.picks_owed(10) == 5)
	var first := _names(PerkBook.offers())
	_check("first offer is tier 1 of each branch: %s" % [first],
		first == ["checksum", "buffer_overflow", "overclock"])
	_check("a pick at LV 2 works once, the branch moves on",
		PerkBook.pick(&"checksum", 2) and not PerkBook.pick(&"overclock", 2)
		and _names(PerkBook.offers())[0] == "redundancy")
	_check("crit x1.75 on a low roll, Escalation +8% per combo step",
		is_equal_approx(PerkBook.damage_scale(1, 0.5), 1.0)
		and PerkBook.pick(&"buffer_overflow", 4) and is_equal_approx(PerkBook.damage_scale(1, 0.1), 1.75)
		and PerkBook.pick(&"escalation", 6) and is_equal_approx(PerkBook.damage_scale(3, 0.9), 1.16))
	_check("takedowns open earlier with Power and Kill Switch, capped at 60%",
		is_equal_approx(PerkBook.takedown_threshold(0.25, 5), 0.3)
		and PerkBook.pick(&"kill_switch", 8) and is_equal_approx(PerkBook.takedown_threshold(0.25, 0), 0.33)
		and is_equal_approx(PerkBook.takedown_threshold(0.55, 10), 0.6))
	PerkBook.clear()


func _test_cap() -> void:
	prog.reset()
	prog.add_xp(100000)
	var at_cap: bool = prog.level == prog.max_level and prog.xp == 0
	prog.add_xp(500)
	_check("XP stops at level 10 (LV %d)" % prog.level, at_cap and prog.level == 10 and prog.xp == 0)
	prog.reset()


func _test_player() -> void:
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(40, 1, 40)
	shape.shape = box
	shape.position.y = -0.5
	floor_body.add_child(shape)
	root.add_child(floor_body)
	var player = (load("res://player/player.tscn") as PackedScene).instantiate()
	root.add_child(player)
	await _frames(6)
	var combat = player.combat
	var base_speed: float = player.max_speed
	prog.stats.clock = 4
	prog.stats.emit_changed()
	await _frames(1)
	var clock_speed: float = combat.attack_speed
	PerkBook._taken.append(&"pipelining")
	prog.stats.emit_changed()
	_check("Clock speeds up hits (x%.2f), Pipelining adds 12%% (x%.2f)"
		% [clock_speed, combat.attack_speed],
		is_equal_approx(clock_speed, 1.2) and is_equal_approx(combat.attack_speed, 1.2 * 1.12))
	var health = player.health
	PerkBook._taken.append(&"redundancy")
	health.take_damage(99999)
	var saved: bool = health.current_hp == 1 and not health.is_dead()
	health.reset()
	health.take_damage(99999)
	_check("Redundancy: the first fatal hit leaves 1 HP, the second kills",
		saved and health.is_dead())
	health.reset()
	await _frames(2)
	PerkBook._taken.append(&"hardened_kernel")
	var before: int = health.current_hp
	health.take_damage(20)
	await _frames(1)
	_check("Hardened Kernel gives back 15%% of a hit (lost %d of 20)" % (before - health.current_hp),
		before - health.current_hp == 17)
	PerkBook._taken.append(&"checksum")
	var hp: int = health.current_hp
	events.enemy_killed.emit(&"bug", 10, Vector3.ZERO)
	_check("Checksum: a kill heals 4 HP", health.current_hp == hp + 4)
	PerkBook._taken.append(&"overclock")
	var walk: float = player.max_speed
	player.dodged.emit()
	var fast: float = player.max_speed
	await create_timer(PerkBook.OVERCLOCK_SECONDS + 0.2).timeout
	_check("Overclock: +25%% move speed after a dodge, then back (%.2f -> %.2f -> %.2f)"
		% [walk, fast, player.max_speed],
		is_equal_approx(fast, walk * 1.25) and is_equal_approx(player.max_speed, walk)
		and walk > base_speed)
	var glow = player.get_node("LevelGlow")
	var dim: float = glow.aura_energy()
	prog.add_xp(prog.xp_to_next() + prog.xp_to_next(2))
	await _frames(2)
	_check("level glow: off at LV 1, brighter after levelling (%.2f -> %.2f)"
		% [dim, glow.aura_energy()], dim == 0.0 and glow.aura_energy() > 0.0)
	var trail = load("res://combat/vfx/blade_trail.gd")
	_check("blade trail grows with the level (boost %.2f at LV %d)"
		% [trail.level_boost(), prog.level], trail.level_boost() > 0.0)
	player.queue_free()
	floor_body.queue_free()
	await _frames(2)


func _test_screen() -> void:
	prog.reset()
	prog.add_xp(prog.xp_to_next())
	var hint = load("res://ui/hud/stats_hint.gd").new()
	root.add_child(hint)
	_check("HUD says a perk waits: '%s'" % hint.text, hint.text.contains("pick a perk"))
	var screen = (load("res://progression/screen/progression_screen.tscn") as PackedScene).instantiate()
	root.add_child(screen)
	await _frames(2)
	screen.visible = true
	screen._refresh()
	await _frames(1)
	var lines: int = screen._perks.get_child_count()
	var picked: bool = screen.pick_perk(1)
	_check("Tab screen offers 3 perks and takes the second (%d lines)" % lines,
		lines >= 4 and picked and PerkBook.has(&"buffer_overflow") and not screen.pick_perk(0))
	hint.refresh()
	_check("after the pick the hint goes back to stats", not hint.text.contains("perk"))
	screen.queue_free()
	hint.queue_free()
	prog.reset()


func _names(perks: Array) -> Array:
	return perks.map(func(p) -> String: return String(p.id))


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _check(label: String, ok: bool) -> void:
	checks += 1
	if not ok:
		failures += 1
	print(("PASS  " if ok else "FAIL  ") + label)
