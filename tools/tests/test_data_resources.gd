extends SceneTree
## Headless test for AttackData, StatBlock, EnemyData and SkillData.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_data_resources.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

var failures := 0


func _init() -> void:
	_test_attack()
	_test_stats()
	_test_enemy()
	_test_skill()
	print("DONE, failures: %d" % failures)
	quit(1 if failures > 0 else 0)


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		failures += 1


func _test_attack() -> void:
	var a1 := AttackData.new()
	var a2 := AttackData.new()
	a1.next_attack = a2
	_check("hitbox off before window", not a1.is_active_at(0.1))
	_check("hitbox on inside window", a1.is_active_at(0.2))
	_check("hitbox off at window end", not a1.is_active_at(0.3))
	_check("chain inside combo window", a1.can_chain_at(0.6))
	_check("no chain after combo window", not a1.can_chain_at(0.8))
	_check("last attack never chains", not a2.can_chain_at(0.4))
	# A spin with 3 hits: the window is cut into 3 pulses (hitbox switches on 3 times).
	var spin := AttackData.new()
	spin.active_start = 0.1
	spin.active_end = 0.7
	spin.hits = 3
	var switch_ons := 0
	var was_on := false
	for frame in 60:
		var on := spin.is_active_at(frame / 60.0)
		if on and not was_on:
			switch_ons += 1
		was_on = on
	_check("3-hit attack switches its hitbox on 3 times", switch_ons == 3)
	_check("pulses stay inside the window", not spin.is_active_at(0.05) and not spin.is_active_at(0.75))


func _test_stats() -> void:
	var s := StatBlock.new()
	_check("base max hp", s.max_hp() == 100)
	s.integrity = 3
	_check("integrity adds hp", s.max_hp() == 130)
	s.power = 5
	_check("power scales damage", s.scale_damage(10) == 14)
	var changed := [false]
	s.changed.connect(func() -> void: changed[0] = true)
	s.add_point(StatBlock.Stat.CLOCK)
	_check("add_point raises clock", s.clock == 1)
	_check("add_point emits changed", changed[0])
	_check("clock scales speed", is_equal_approx(s.speed_multiplier(), 1.05))


func _test_enemy() -> void:
	var e := EnemyData.new()
	_check("enemy without stats defaults", e.max_hp() == 100 and e.attack_damage() == 0)
	e.stats = StatBlock.new()
	e.stats.base_hp = 30
	e.stats.power = 10
	e.stats.clock = 2
	e.attack = AttackData.new()
	_check("enemy hp from stats", e.max_hp() == 30)
	_check("enemy damage scaled", e.attack_damage() == 18)
	_check("enemy speed scaled", is_equal_approx(e.chase_speed_scaled(), 4.95))


func _test_skill() -> void:
	var k := SkillData.new()
	k.unlock_region = &"memory"
	k.required_level = 2
	var none: Array[StringName] = []
	var memory: Array[StringName] = [&"memory"]
	_check("locked without region", not k.is_unlocked(none, 5))
	_check("locked below level", not k.is_unlocked(memory, 1))
	_check("unlocked with both", k.is_unlocked(memory, 2))
