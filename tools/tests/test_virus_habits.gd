extends SceneTree
## Headless test for what the Virus boss learns and how it picks its moves (9.3), without a
## level: VirusHabits (weapon and dodge counters, learning, forgetting, resistance, aim lead),
## the weapon lookup from a real PlayerCombat and weapon files, VirusHurtbox's resistance,
## VirusTactics' rules and the boss bar's text.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_virus_habits.gd
## Boss classes are only used untyped here: they need autoloads to compile.
## Prints PASS/FAIL per check and exits with 1 if anything failed.

const EXPECTED_CHECKS := 33

var failures := 0
var checks := 0


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	_test_weapon_learning()
	_test_dodge_sides()
	await _test_weapon_lookup_and_resistance()
	_test_tactics()
	await _test_bar_text()
	_check("all %d checks ran (got %d)" % [EXPECTED_CHECKS, checks], checks == EXPECTED_CHECKS)
	print("RESULT: ", "OK" if failures == 0 else "%d FAILED" % failures)
	quit(1 if failures > 0 else 0)


func _check(label: String, ok: bool) -> void:
	checks += 1
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failures += 1


func _habits() -> Node:
	var h: Node = (load("res://enemies/virus_boss/virus_habits.gd") as Script).new()
	var body := Node3D.new()
	root.add_child(body)
	h.boss = body
	body.add_child(h)
	return h


func _test_weapon_learning() -> void:
	var h := _habits()
	var learned: Array = []
	h.weapon_learned.connect(func(id: StringName) -> void: learned.append(id))
	for i in 5:
		h.note_weapon(&"data_cable")
	_check("5 hits are not enough to learn", h.learned_weapon == &"")
	h.note_weapon(&"data_cable")
	_check("6 cable hits: learned CABLE", h.learned_weapon == &"data_cable" and learned == [&"data_cable"])
	_check("resists the learned weapon by half", is_equal_approx(h.damage_scale(&"data_cable"), 0.5))
	_check("other weapons hit in full", is_equal_approx(h.damage_scale(&"kill_blade"), 1.0))
	for i in 8:
		h.note_weapon(&"kill_blade")
	_check("switching to the blade: learns BLADE as the window rolls", h.learned_weapon == &"kill_blade")
	_check("the window keeps only the last 12 hits", h.weapon_log.size() == 12)
	var forgot := [0]
	h.forgotten.connect(func() -> void: forgot[0] += 1)
	h.forget()
	_check("forget: nothing learned, logs empty, signal once",
		h.learned_weapon == &"" and h.weapon_log.is_empty() and forgot[0] == 1)
	_check("after forget the blade hits in full", is_equal_approx(h.damage_scale(&"kill_blade"), 1.0))
	h.get_parent().free()


func _test_dodge_sides() -> void:
	var h := _habits()
	var from := Vector3(0, 0, 5)  # the boss stands at the origin, the player south of it
	_check("dodge across to +X is right", h.side_of(Vector3.RIGHT, from) == &"right")
	_check("dodge across to -X is left", h.side_of(Vector3.LEFT, from) == &"left")
	_check("dodge away is back", h.side_of(Vector3.BACK, from) == &"back")
	_check("dodge toward the boss is in", h.side_of(Vector3.FORWARD, from) == &"in")
	_check("no lead before anything is learned", h.lead_point(from) == from)
	for i in 3:
		h.note_dodge(&"left")
	_check("3 left dodges: learned LEFT", h.learned_dodge == &"left")
	_check("no lead before phase 3", h.lead_point(from) == from)
	h.phase = 3
	var lead: Vector3 = h.lead_point(from)
	_check("phase 3 aims 1.25 m to the player's left", lead.is_equal_approx(from + Vector3.LEFT * 1.25))
	h.reset()
	_check("reset goes back to phase 1", h.phase == 1)
	h.get_parent().free()


## A stand-in player that owns a real PlayerCombat with the real cable and blade.
func _test_weapon_lookup_and_resistance() -> void:
	var fake_script := GDScript.new()
	fake_script.source_code = "extends Node3D\nvar combat: Node\n"
	fake_script.reload()
	var player: Node3D = fake_script.new()
	root.add_child(player)
	var combat: Node = (load("res://player/player_combat.gd") as Script).new()
	combat.left_weapon = load("res://combat/weapons/kill_blade.tres")
	combat.right_weapon = load("res://combat/weapons/data_cable.tres")
	player.combat = combat
	var hitbox: Area3D = (load("res://components/hitbox.gd") as Script).new()
	hitbox.damage = 20
	player.add_child(hitbox)
	hitbox.owner = player
	var lookup: Script = load("res://enemies/virus_boss/virus_habits.gd")
	_check("no attack playing: no weapon", lookup.weapon_of(hitbox) == &"")
	combat.current = combat.right_weapon.chain[2]
	_check("a cable chain hit counts as CABLE", lookup.weapon_of(hitbox) == &"data_cable")
	combat.current = combat.left_weapon.links[0]
	_check("a blade link hit counts as BLADE", lookup.weapon_of(hitbox) == &"kill_blade")

	var h := _habits()
	var health: Node = (load("res://components/health_component.gd") as Script).new()
	health.max_hp = 100
	h.add_child(health)
	var hurtbox: Area3D = (load("res://enemies/virus_boss/virus_hurtbox.gd") as Script).new()
	hurtbox.health = health
	hurtbox.habits = h
	h.add_child(hurtbox)
	hurtbox.hit.connect(h._on_hit)  # done in _ready when the scene sets the hurtbox
	var resisted: Array = []
	hurtbox.resisted.connect(func(id: StringName) -> void: resisted.append(id))
	for i in 6:
		h.note_weapon(&"kill_blade")
	hurtbox._on_area_entered(hitbox)
	_check("learned BLADE: a 20 blade hit does 10", health.current_hp == 90 and resisted == [&"kill_blade"])
	combat.current = combat.right_weapon.chain[0]
	hurtbox._on_area_entered(hitbox)
	_check("a 20 cable hit does 20", health.current_hp == 70)
	_check("the hurtbox counted both hits", h.weapon_log.size() == 8)
	h.get_parent().free()
	player.free()
	combat.free()


func _test_tactics() -> void:
	var h := _habits()
	var t: Node = (load("res://enemies/virus_boss/virus_tactics.gd") as Script).new()
	t.habits = h
	t.rng_seed = 7
	h.add_child(t)
	_check("phase 1 start: no summon yet, melee when ready", t.next_action(1, 2.0, 0, true) == &"Melee")
	t.cooldowns[&"Summon"] = 0.0
	_check("summon when its cooldown is over", t.next_action(1, 2.0, 0, true) == &"Summon")
	_check("no summon with 3 minions alive", t.next_action(1, 2.0, 3, false) == &"")
	_check("phase 2 opens with glitch zones", t.next_action(2, 8.0, 3, false) == &"Glitch")
	for i in 6:
		h.note_weapon(&"data_cable")
	_check("learned CABLE: Lunge between 4 and 12 m", t.counter_for(8.0) == &"Lunge" and t.counter_for(2.0) == &"")
	_check("no Lunge in phase 1, Lunge from phase 2", t.counter_for(8.0, 1) == &"" and t.counter_for(8.0, 2) == &"Lunge")
	h.forget()
	for i in 6:
		h.note_weapon(&"kill_blade")
	_check("learned BLADE: Repulse only up close", t.counter_for(3.0) == &"Repulse" and t.counter_for(8.0) == &"")
	_check("Repulse only in phase 3", t.counter_for(3.0, 2) == &"" and t.counter_for(3.0, 3) == &"Repulse")
	h.get_parent().free()


func _test_bar_text() -> void:
	var boss: Node3D = (load("res://enemies/virus_boss/virus_boss.tscn") as PackedScene).instantiate()
	root.add_child(boss)
	await process_frame
	var bar: Node = boss.get_node("VirusBar")
	_check("bar text before learning", bar.learned_text() == "PHASE 1/3   virus is learning...")
	for i in 6:
		boss.habits.note_weapon(&"data_cable")
	for i in 3:
		boss.habits.note_dodge(&"left")
	_check("bar text after learning", bar.learned_text() == "PHASE 1/3   virus learned: CABLE + dodge LEFT")
	boss.free()
