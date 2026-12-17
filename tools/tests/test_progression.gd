extends SceneTree
## Headless test for the Progression autoload (7.2): XP curve, level up with carry-over,
## stat points, XP from enemy kills and region repairs, reset on a new game; stats on the
## real player (7.2 step 2): Integrity -> max HP, Power -> hit damage, Clock -> top speed,
## kept through respawn, applied to a player that comes in later.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_progression.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

const PLAYER_PATH := "res://player/player.tscn"
const DUMMY_PATH := "res://combat/training_dummy.tscn"
const DEAD_LINK := "res://world/regions/dead_link.tscn"
const RECYCLE_BIN := "res://world/regions/recycle_bin.tscn"
const SCENE_CHECK := "res://tools/tests/fixtures/progression_scene_check.tscn"

var failures := 0


func _init() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		failures += 1


func _run() -> void:
	var prog: Node = root.get_node("Progression")
	var events: Node = root.get_node("Events")
	var gs: Node = root.get_node("GameState")
	var xp_events: Array = []
	var level_events: Array = []
	events.xp_changed.connect(func(c: int, n: int, l: int) -> void: xp_events.append([c, n, l]))
	events.level_up.connect(func(l: int) -> void: level_events.append(l))

	prog.reset()
	xp_events.clear()
	_check("starts at level 1, 0 XP, 0 points",
		prog.level == 1 and prog.xp == 0 and prog.unspent_points == 0)
	_check("curve 50, 75, 100",
		prog.xp_to_next(1) == 50 and prog.xp_to_next(2) == 75 and prog.xp_to_next(3) == 100)

	prog.add_xp(49)
	_check("49 XP: still level 1", prog.level == 1 and prog.xp == 49 and level_events.is_empty())
	_check("xp_changed(49, 50, 1)", xp_events.back() == [49, 50, 1])
	prog.add_xp(1)
	_check("50 XP: level 2, XP back to 0", prog.level == 2 and prog.xp == 0)
	_check("level_up(2) once", level_events == [2])
	_check("one point per level", prog.unspent_points == 1)
	_check("xp_changed(0, 75, 2)", xp_events.back() == [0, 75, 2])

	prog.add_xp(0)
	prog.add_xp(-5)
	_check("zero or negative XP changes nothing", prog.xp == 0 and xp_events.size() == 2)

	# 200 XP at level 2: 75 -> level 3, 100 -> level 4, 25 left (needs 125 next).
	level_events.clear()
	prog.add_xp(200)
	_check("200 XP at once: two levels", level_events == [3, 4] and prog.level == 4)
	_check("carry-over 25 / 125", prog.xp == 25 and prog.xp_to_next() == 125)
	_check("three points in total", prog.unspent_points == 3)
	_check("one xp_changed for the whole reward", xp_events.back() == [25, 125, 4])

	prog.reset()
	events.enemy_killed.emit(&"bug", 10, Vector3.ZERO)
	events.enemy_killed.emit(&"worm", 6, Vector3.ZERO)
	_check("enemy kills add their XP (10 + 6)", prog.xp == 16)

	prog.reset()
	# The delay is only for the HUD; checked on its own below.
	var delay: float = prog.region_xp_delay
	prog.region_xp_delay = 0.0
	events.region_repaired.emit(&"memory")
	# 100 XP: level 2 (50), 50 left of 75.
	_check("region repair gives 100 XP", prog.level == 2 and prog.xp == 50)
	events.region_repaired.emit(&"memory")
	_check("same region pays only once", prog.level == 2 and prog.xp == 50)
	events.region_repaired.emit(&"network")
	_check("another region pays again", prog.level == 3 and prog.xp == 75)

	events.player_died.emit()
	_check("dying keeps progress", prog.level == 3 and prog.xp == 75)

	gs.scene_change_started.emit("res://world/world_test.tscn")
	_check("other scene change keeps progress", prog.level == 3)
	gs.scene_change_started.emit(gs.GAME_SCENE)
	_check("new game resets", prog.level == 1 and prog.xp == 0 and prog.unspent_points == 0)
	_check("reset tells the HUD", xp_events.back() == [0, 50, 1])
	events.region_repaired.emit(&"memory")
	_check("after reset regions pay again", prog.level == 2)

	# With the delay the XP arrives later, after the HUD's "repaired" message.
	prog.reset()
	prog.region_xp_delay = 0.2
	events.region_repaired.emit(&"storage")
	_check("delayed: no XP right away", prog.level == 1 and prog.xp == 0)
	await create_timer(0.35).timeout
	_check("delayed: XP after the delay", prog.level == 2 and prog.xp == 50)
	events.region_repaired.emit(&"network")
	prog.reset()
	await create_timer(0.35).timeout
	_check("reset drops XP still waiting", prog.level == 1 and prog.xp == 0)
	prog.region_xp_delay = delay
	_check("default delay 1.5 s", is_equal_approx(delay, 1.5))
	prog.reset()

	await _player_stats(prog, events)
	_test_scene()
	await _hidden_rooms(prog)

	print("DONE failures=%d" % failures)
	quit(1 if failures > 0 else 0)


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _tap(action: StringName) -> void:
	for pressed: bool in [true, false]:
		var ev := InputEventAction.new()
		ev.action = action
		ev.pressed = pressed
		Input.parse_input_event(ev)
		Input.flush_buffered_events()


func _spawn_player() -> Node:
	var player: Node = (load(PLAYER_PATH) as PackedScene).instantiate()
	root.add_child(player)
	player.global_position = Vector3(0, 0.05, 0)
	await _frames(5)
	return player


func _player_stats(prog: Node, events: Node) -> void:
	var hp_events: Array = []
	events.player_health_changed.connect(func(c: int, m: int) -> void: hp_events.append([c, m]))
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(60, 1, 60)
	shape.shape = box
	shape.position = Vector3(0, -0.5, 0)
	floor_body.add_child(shape)
	root.add_child(floor_body)

	var stats: StatBlock = prog.stats
	_check("player stats start at 0/0/0", stats.integrity == 0 and stats.power == 0 and stats.clock == 0)
	var player: Node = await _spawn_player()
	_check("player got a PlayerStatLink", player.has_node(^"PlayerStatLink"))
	_check("no stats: 100 HP, 4.5 m/s",
		player.health.max_hp == 100 and is_equal_approx(player.max_speed, 4.5))

	_check("no point: spend_point is false", not prog.spend_point(StatBlock.Stat.INTEGRITY))
	_check("no point: nothing changed", stats.integrity == 0 and player.health.max_hp == 100)

	prog.add_xp(50)
	_check("Integrity point spent", prog.spend_point(StatBlock.Stat.INTEGRITY) and prog.unspent_points == 0)
	_check("Integrity +1: 110 / 110 HP", player.health.max_hp == 110 and player.health.current_hp == 110)
	_check("HUD hears 110 / 110", hp_events.back() == [110, 110])

	prog.add_xp(75)
	prog.spend_point(StatBlock.Stat.CLOCK)
	_check("Clock +1: 4.725 m/s", is_equal_approx(player.max_speed, 4.725))

	# Power +3 (bonus, no point needed): blade slash 12 x 1.24 = 14.88 -> 15.
	for i in 3:
		prog.add_bonus(StatBlock.Stat.POWER)
	_check("bonus costs no point", stats.power == 3 and prog.unspent_points == 0)
	var dummy: Node = (load(DUMMY_PATH) as PackedScene).instantiate()
	root.add_child(dummy)
	dummy.global_position = Vector3(0, 0, 1.5)  # in front (+Z), inside blade reach
	await _frames(10)
	_tap(&"attack_light")
	await _frames(20)
	_check("Power +3: blade hit 12 -> 15 (got %d)" % dummy.last_damage,
		dummy.hits == 1 and dummy.last_damage == 15)
	dummy.queue_free()

	player.health.take_damage(30)
	player.health.kill()
	prog.add_bonus(StatBlock.Stat.INTEGRITY)
	_check("while dead: max HP 120, still dead", player.health.max_hp == 120 and player.health.is_dead())
	var start := Time.get_ticks_msec()
	while player.health.is_dead() and Time.get_ticks_msec() - start < 6000:
		await physics_frame
	_check("respawn fills to the new max (120)", player.health.current_hp == 120)

	player.queue_free()
	await _frames(2)
	var late: Node = await _spawn_player()
	_check("later player gets the stats: 120 HP, 4.725 m/s",
		late.health.max_hp == 120 and late.health.current_hp == 120 and is_equal_approx(late.max_speed, 4.725))

	prog.reset()
	_check("reset: stats back to 0, same object", prog.stats == stats and stats.integrity == 0 \
		and stats.power == 0 and stats.clock == 0)
	_check("reset: player back to 100 HP, 4.5 m/s",
		late.health.max_hp == 100 and late.health.current_hp == 100 and is_equal_approx(late.max_speed, 4.5))
	_check("tres on disk untouched", (load("res://progression/player_stats.tres") as StatBlock).power == 0)
	late.queue_free()
	floor_body.queue_free()
	await _frames(2)


## The real test scene started as the main scene in its own Godot process, like F6 does
## (autoloads and scene enter the tree together). The fixture prints SCENE PASS/FAIL lines.
func _test_scene() -> void:
	var output: Array = []
	var args := PackedStringArray(["--headless", "--path", ProjectSettings.globalize_path("res://"),
		SCENE_CHECK])
	var code := OS.execute(OS.get_executable_path(), args, output, true)
	var text := "\n".join(output)
	var lines := 0
	for line in text.split("\n"):
		if line.begins_with("SCENE PASS ") or line.begins_with("SCENE FAIL "):
			lines += 1
			_check("F6 scene: " + line.substr(11), line.begins_with("SCENE PASS "))
	_check("F6 scene ran all its checks (exit %d, %d checks)" % [code, lines],
		code == 0 and lines == 6 and text.contains("SCENE_DONE failures=0"))


## Hidden room rewards (7.2 step 3), in the real room scenes: StatReward listens to the
## room's own signal and pays once.
func _hidden_rooms(prog: Node) -> void:
	prog.reset()
	var dead_link: Node = (load(DEAD_LINK) as PackedScene).instantiate()
	root.add_child(dead_link)
	await _frames(2)
	var reward: Node = dead_link.get_node_or_null(^"Interactions/StatReward")
	var sequence: Node = dead_link.get_node(^"Interactions/RouterSequence")
	_check("dead link has a StatReward", reward != null)
	if reward:
		_check("dead link: listens to link_restored", sequence.is_connected(&"link_restored", reward.grant))
		_check("dead link: nothing before the puzzle", prog.stats.clock == 0 and prog.xp == 0 and not reward.is_granted())
		sequence.link_restored.emit()
		# 60 XP at level 1: level 2 with 10 left; Clock +1 is free, no point used.
		_check("dead link: Clock +1 and 60 XP", prog.stats.clock == 1 and prog.level == 2 and prog.xp == 10)
		_check("dead link: bonus costs no point", prog.unspent_points == 1)
		sequence.link_restored.emit()
		_check("dead link: pays only once", prog.stats.clock == 1 and prog.level == 2 and prog.xp == 10)
	dead_link.queue_free()

	prog.reset()
	var bin: Node = (load(RECYCLE_BIN) as PackedScene).instantiate()
	root.add_child(bin)
	await _frames(2)
	reward = bin.get_node_or_null(^"Interactions/StatReward")
	var signature: Node = bin.get_node(^"Interactions/SignatureReward")
	_check("recycle bin has a StatReward", reward != null)
	if reward:
		_check("recycle bin: listens to signature_acquired",
			signature.is_connected(&"signature_acquired", reward.grant))
		signature.signature_acquired.emit()
		_check("recycle bin: Integrity +1, no XP", prog.stats.integrity == 1 and prog.xp == 0 and prog.level == 1)
		signature.signature_acquired.emit()
		_check("recycle bin: pays only once", prog.stats.integrity == 1)
	bin.queue_free()
	prog.reset()
	await _frames(2)
