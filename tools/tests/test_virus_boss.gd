extends SceneTree
## Headless test for the Virus boss (9.3) in the real Core arena with a stand-in player:
## waits until the fight starts, walks to the player and swings, phase changes at the HP
## thresholds, a reset after the player's death, and the death.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_virus_boss.gd
## Boss classes are only used untyped here: they need the Events autoload to compile.
## Prints PASS/FAIL per check and exits with 1 if anything failed.

const WORLD_PATH := "res://world/world.tscn"
const NAV := preload("res://world/navigation/world_navigation.tscn")
const CORE := "Navigation/Core"
## Every _check below; fewer means a script error skipped some.
const EXPECTED_CHECKS := 54

## Loaded at run time: compiling them with this script would happen before the Events
## autoload exists (same as test_bug.gd).
var boss_scene: PackedScene
var hurtbox_script: Script
var health_script: Script
var events: Node

var failures := 0
var checks := 0
var world: Node3D
var nav: Node3D
var map: RID
var player: CharacterBody3D
var player_health: Node


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	events = get_root().get_node("Events")
	boss_scene = load("res://enemies/virus_boss/virus_boss.tscn")
	hurtbox_script = load("res://components/hurtbox.gd")
	health_script = load("res://components/health_component.gd")
	world = (load(WORLD_PATH) as PackedScene).instantiate() as Node3D
	# The Core's own boss and arena (9.4) have their own test (test_boss_arena.gd); these
	# checks place bosses by hand, so the arena's would stand in the way.
	world.get_node(CORE + "/Arena").free()
	world.get_node(CORE + "/VirusBoss").free()
	root.add_child(world)
	nav = NAV.instantiate() as Node3D
	root.add_child(nav)
	map = (nav.get_node("Main") as NavigationRegion3D).get_navigation_map()
	_make_player()
	await _settle()

	_test_phase_math()
	await _test_dormant_chase_swing()
	await _test_phases_reset_and_death()
	await _test_summon()
	await _test_glitch_zones()
	await _test_counter_moves()
	await _test_tells()
	await _test_stagger()
	await _test_last_phase_windups()

	Engine.time_scale = 1.0
	_check("all %d checks ran (got %d)" % [EXPECTED_CHECKS, checks], checks == EXPECTED_CHECKS)
	print("RESULT: ", "OK" if failures == 0 else "%d FAILED" % failures)
	quit(1 if failures > 0 else 0)


func _check(label: String, ok: bool) -> void:
	checks += 1
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failures += 1


func _test_phase_math() -> void:
	var phases: Node = (load("res://enemies/virus_boss/virus_phases.gd") as Script).new()
	_check("phase 1 at full HP", phases.phase_for(1.0) == 1)
	_check("phase 2 at 50 %", phases.phase_for(0.5) == 2)
	_check("phase 3 at 20 %", phases.phase_for(0.2) == 3)
	_check("three phases", phases.last_phase() == 3)
	phases.free()


func _test_dormant_chase_swing() -> void:
	var e := await _make_boss()
	var boss: Node3D = e.boss
	var start := boss.global_position
	await _frames(60)
	_check("waits in Dormant before the fight", boss.state_machine.get_current_name() == &"Dormant")
	_check("does not move before the fight", boss.global_position.distance_to(start) < 0.1)
	player.global_position = _core_pos(Vector3(0, 0, -6))
	boss.start_fight()
	_check("start_fight goes to Chase", boss.state_machine.get_current_name() == &"Chase")
	var hp_before: int = player_health.current_hp
	Engine.time_scale = 2.0
	var frames := await _frames_until(func() -> bool: return player_health.current_hp < hp_before, 900)
	Engine.time_scale = 1.0
	_check("walked to the player and swung", e.states.has(&"Melee"))
	_check("the swing hurt the player (%d frames)" % frames, player_health.current_hp < hp_before)
	_check("came near the player", boss.flat_distance_to(player.global_position) < 5.0)
	_free(e)
	player_health.reset()


func _test_phases_reset_and_death() -> void:
	var e := await _make_boss()
	var boss: Node3D = e.boss
	var home: Vector3 = boss.global_position
	var changed: Array[int] = []
	boss.phases.phase_changed.connect(func(p: int) -> void: changed.append(p))
	boss.start_fight()
	var max_hp: int = boss.health.max_hp
	boss.health.take_damage(int(max_hp * 0.4))
	_check("phase 2 below 66 %", boss.phases.phase == 2)
	_check("a phase change plays Shift", boss.state_machine.get_current_name() == &"Shift")
	var hp_in_shift: int = boss.health.current_hp
	boss.health.take_damage(50)
	_check("no damage during Shift", boss.health.current_hp == hp_in_shift)
	# Real time: the i-frames count real milliseconds (HealthComponent).
	await _frames_until(func() -> bool: return boss.state_machine.get_current_name() != &"Shift", 400)
	boss.health.take_damage(int(max_hp * 0.3))
	_check("phase 3 below 33 %", boss.phases.phase == 3 and changed == [2, 3])
	boss.global_position = home + Vector3(3, 0, 0)
	boss.reset_fight()
	_check("reset: full HP, phase 1, home, Dormant",
		boss.health.current_hp == max_hp and boss.phases.phase == 1
		and boss.global_position.distance_to(home) < 0.1
		and boss.state_machine.get_current_name() == &"Dormant")
	var defeated := [0]
	var killed: Array = []
	boss.defeated.connect(func() -> void: defeated[0] += 1)
	events.enemy_killed.connect(func(id: StringName, _xp: int, _p: Vector3) -> void: killed.append(id))
	boss.start_fight()
	boss.health.kill()
	await _frames(2)
	_check("death goes to Dead", boss.state_machine.get_current_name() == &"Dead")
	_check("defeated sent once, enemy_killed says virus", defeated[0] == 1 and killed == [&"virus"])
	boss.reset_fight()
	_check("a dead boss is not reset", boss.state_machine.get_current_name() == &"Dead")
	_free(e)


func _test_summon() -> void:
	var e := await _make_boss()
	var boss: Node3D = e.boss
	player.global_position = _core_pos(Vector3(0, 0, -6))
	boss.tactics.cooldowns[&"Summon"] = 0.0
	# The fight calls one Bug by default (B6); two here so the freed-Bug count is checked.
	boss.spawner.summon_count = 2
	boss.start_fight()
	await _frames(3)
	_check("phase 1 opens with Summon when it is ready", e.states.has(&"Summon"))
	await _frames_until(func() -> bool: return boss.spawner.alive_minions() > 0, 200)
	_check("two Bugs called into the arena", boss.spawner.alive_minions() == 2)
	# B6: a boss-fight Bug bites softer, and finishing it with a takedown heals the player.
	var bug: Node = boss.spawner.minions[0]
	_check("a summoned Bug bites for minion_bite_damage",
		(bug.get_node("AttackHitbox") as Hitbox).damage == boss.spawner.minion_bite_damage)
	player_health.current_hp = 100
	bug.get_node("TakedownTarget").executed.emit()
	_check("a takedown on a summoned Bug heals the player",
		player_health.current_hp == 100 + boss.spawner.takedown_heal)
	player_health.reset()
	# A Bug the player kills is freed while the spawner still lists it (the old typed lambda
	# errored on it and counted 0, so max_minions never held and the arena filled up).
	(boss.spawner.minions[0] as Node).free()
	_check("a freed Bug is not counted, the other one is", boss.spawner.alive_minions() == 1)
	_check("the freed Bug leaves the list", boss.spawner.minions.size() == 1)
	var tactics: Node = boss.tactics
	tactics.cooldowns[&"Summon"] = 0.0
	_check("below max_minions a ready Summon is picked",
		tactics.next_action(1, 20.0, tactics.max_minions - 1, false) == &"Summon")
	_check("with max_minions alive there is no new Summon",
		tactics.next_action(1, 20.0, tactics.max_minions, false) != &"Summon")
	boss.reset_fight()
	await _frames(2)
	_check("a reset removes the Bugs", boss.spawner.alive_minions() == 0)
	_free(e)


func _test_glitch_zones() -> void:
	var e := await _make_boss()
	var boss: Node3D = e.boss
	player.global_position = _core_pos(Vector3(0, 0, -6))
	boss.start_fight()
	boss.health.take_damage(int(boss.health.max_hp * 0.4))  # phase 2
	await _frames_until(func() -> bool: return boss.spawner.zones.size() > 0, 400)
	_check("phase 2: Shift then Glitch", e.states.has(&"Shift") and e.states.has(&"Glitch"))
	_check("three zones on the floor", boss.spawner.zones.size() == 3)
	var first: Node3D = boss.spawner.zones[0]
	_check("the first zone lands on the player", first.global_position.distance_to(player.global_position) < 1.0)
	boss.state_machine.transition_to(&"Dormant")  # hold the boss still, only the zones act
	var hp: int = player_health.current_hp
	await _frames_until(func() -> bool: return player_health.current_hp < hp, 200)
	_check("standing in an active zone hurts", player_health.current_hp < hp)
	await _frames_until(func() -> bool: return boss.spawner.zones.is_empty(), 400)
	_check("zones free themselves after a while", boss.spawner.zones.is_empty())
	_free(e)
	player_health.reset()


func _test_counter_moves() -> void:
	var e := await _make_boss()
	var boss: Node3D = e.boss
	boss.tactics.counter_chance = PackedFloat32Array([1.0, 1.0, 1.0])
	# Phase gating of the counters has its own check (test_virus_habits); here they are all open.
	boss.tactics.move_from_phase.clear()
	for i in 6:
		boss.habits.note_weapon(&"data_cable")
	player.global_position = boss.global_position + Vector3(0, 0, -8)
	var start: Vector3 = boss.global_position
	var hp: int = player_health.current_hp
	boss.start_fight()
	await _frames_until(func() -> bool: return e.states.has(&"Lunge"), 30)
	_check("learned CABLE at 8 m: Lunge", e.states.has(&"Lunge"))
	await _frames_until(func() -> bool: return player_health.current_hp < hp, 120)
	_check("the lunge crossed the gap and hit", player_health.current_hp < hp
		and boss.global_position.distance_to(start) > 4.0)
	boss.reset_fight()
	player_health.reset()
	await _frames(40)  # the player's i-frames
	for i in 6:
		boss.habits.note_weapon(&"kill_blade")
	player.global_position = boss.global_position + Vector3(0, 0, -3)
	hp = player_health.current_hp
	boss.start_fight()
	await _frames_until(func() -> bool: return player_health.current_hp < hp, 120)
	_check("learned BLADE up close: Repulse hits", e.states.has(&"Repulse") and player_health.current_hp < hp)
	_free(e)
	player_health.reset()


## B2: every wind-up shows "!" with the danger area on the floor, and both go away the
## moment the move lands (the swing's hitbox, the lunge's dash, the ring's pulse).
func _test_tells() -> void:
	var e := await _make_boss()
	var boss: Node3D = e.boss
	player.global_position = boss.global_position + Vector3(0, 0, -3)
	boss.start_fight()
	await _frames_until(func() -> bool: return boss.state_machine.get_current_name() == &"Melee", 120)
	_check("swing wind-up shows the \"!\"", boss.tell.is_showing())
	_check("swing wind-up marks the arc on the floor", boss.ground_tell.showing() == &"swing")
	await _frames_until(func() -> bool: return not boss.tell.is_showing(), 120)
	_check("the floor mark goes with the \"!\" when the swing lands",
		boss.ground_tell.showing() == &"")
	boss.state_machine.transition_to(&"Lunge")
	await _frames(2)
	_check("lunge wind-up marks a line", boss.ground_tell.showing() == &"lunge")
	_check("the line is as long as the dash",
		is_equal_approx(boss.ground_tell.shown_size().y, boss.moves.lunge_distance))
	boss.state_machine.transition_to(&"Repulse")
	await _frames(2)
	_check("repulse wind-up marks the pulse ring", boss.ground_tell.showing() == &"ring")
	_check("the ring is as wide as the pulse",
		is_equal_approx(boss.ground_tell.shown_size().x, boss.pulse_radius() * 2.0))
	boss.reset_fight()
	await _frames(2)
	_check("a reset clears every warning", not boss.tell.is_showing() and boss.ground_tell.showing() == &"")
	_free(e)
	player_health.reset()


## B4: 60 damage since the last stagger makes the boss reel for 0.8 s, which drops its
## wind-up; damage while it reels does not count toward the next one.
func _test_stagger() -> void:
	var e := await _make_boss()
	var boss: Node3D = e.boss
	player.global_position = boss.global_position + Vector3(0, 0, -3)
	boss.start_fight()
	await _frames_until(func() -> bool: return boss.state_machine.get_current_name() == &"Melee", 120)
	boss.health.take_damage(30)
	_check("30 damage: no stagger yet", boss.state_machine.get_current_name() != &"Stagger"
		and boss.poise_damage == 30)
	boss.health.take_damage(30)
	_check("60 damage: the boss staggers", boss.state_machine.get_current_name() == &"Stagger")
	_check("the stagger drops the swing's warning", not boss.tell.is_showing()
		and boss.ground_tell.showing() == &"")
	boss.health.take_damage(40)
	_check("damage while staggered does not count", boss.poise_damage == 0)
	var frames := await _frames_until(
		func() -> bool: return boss.state_machine.get_current_name() != &"Stagger", 120)
	_check("back to the fight after about 0.8 s (%d frames)" % frames, frames >= 40 and frames <= 60)
	boss.reset_fight()
	_check("a reset clears the stagger count", boss.poise_damage == 0)
	_free(e)
	player_health.reset()


## B5: from phase 3 every wind-up is 15 % shorter, but never under 0.5 s.
func _test_last_phase_windups() -> void:
	var e := await _make_boss()
	var boss: Node3D = e.boss
	_check("phase 1 keeps the wind-up", is_equal_approx(boss.windup_time(0.8), 0.8))
	boss.phases.phase = 3
	_check("phase 3: 0.8 s becomes 0.68 s", is_equal_approx(boss.windup_time(0.8), 0.68))
	_check("phase 3: 0.55 s stops at 0.5 s", is_equal_approx(boss.windup_time(0.55), 0.5))
	_check("phase 3: a 0.4 s wind-up is not made longer", is_equal_approx(boss.windup_time(0.4), 0.4))
	player.global_position = boss.global_position + Vector3(0, 0, -3)
	boss.start_fight()
	await _frames_until(func() -> bool: return boss.state_machine.get_current_name() == &"Melee", 180)
	var frames := await _frames_until(func() -> bool: return boss.hitbox.is_active(), 120)
	# 0.7 s × 0.85 = 0.595 s, about 36 frames (phase 1: 42).
	_check("phase 3 swing comes out after the short wind-up (%d frames)" % frames, frames >= 33 and frames <= 39)
	_free(e)
	player_health.reset()


## A boss on the Core's BossSpawn. Returned dictionary: boss, states (names in order).
func _make_boss() -> Dictionary:
	var boss: Node3D = boss_scene.instantiate()
	var spawn := world.get_node(CORE + "/Markers/BossSpawn") as Node3D
	boss.transform = spawn.global_transform
	root.add_child(boss)
	var e := {"boss": boss, "states": []}
	boss.state_machine.state_changed.connect(func(_from: StringName, to: StringName) -> void: e.states.append(to))
	await _frames(5)
	return e


func _free(e: Dictionary) -> void:
	if is_instance_valid(e.boss):
		e.boss.free()


func _core_pos(local: Vector3) -> Vector3:
	return (world.get_node(CORE) as Node3D).global_transform * local


## A stand-in for the player: in the "player" group (Perception finds it), can be hit.
func _make_player() -> void:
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
	player_health = health_script.new()
	player_health.name = "HealthComponent"
	player_health.max_hp = 500
	player_health.invulnerable_time = 0.5
	player.add_child(player_health)
	var hurtbox: Area3D = hurtbox_script.new()
	hurtbox.collision_layer = 64
	hurtbox.collision_mask = 32
	hurtbox.health = player_health
	var hurt_shape := CollisionShape3D.new()
	hurt_shape.shape = capsule
	hurt_shape.position.y = 0.9
	hurtbox.add_child(hurt_shape)
	player.add_child(hurtbox)
	root.add_child(player)
	player.global_position = _core_pos(Vector3(0, 0, -13))


func _settle() -> void:
	var it := NavigationServer3D.map_get_iteration_id(map)
	var frames := 0
	while NavigationServer3D.map_get_iteration_id(map) == it and frames < 600:
		await physics_frame
		frames += 1
	for i in 30:
		await physics_frame


func _frames_until(done: Callable, max_frames: int) -> int:
	for i in max_frames:
		if done.call():
			return i
		await physics_frame
	return max_frames


func _frames(count: int) -> void:
	for i in count:
		await physics_frame
