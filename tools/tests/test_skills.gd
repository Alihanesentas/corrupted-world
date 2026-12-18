extends SceneTree
## Headless test for the skills (7.3): locked until the region is repaired, the delayed
## skill_unlocked message, cooldowns (4 / 8 / 6 s), refusal while attacking or dead, and
## each effect on training dummies: Cache Dash (6 m through two dummies, 15 damage each,
## untouchable, collides with enemies again after), Ping (6 m, 1 damage not scaled by Power,
## glow), Defrag Sweep (3 m, 20 x Power, once per sweep).
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_skills.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

const PLAYER_PATH := "res://player/player.tscn"
const DUMMY_PATH := "res://combat/training_dummy.tscn"
const ENEMY_LAYER := 3

var failures := 0


func _init() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		failures += 1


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


func _dummy(at: Vector3) -> Node:
	var dummy: Node = (load(DUMMY_PATH) as PackedScene).instantiate()
	root.add_child(dummy)
	dummy.global_position = at
	return dummy


func _run() -> void:
	var prog: Node = root.get_node("Progression")
	var regions: Node = root.get_node("RegionState")
	var events: Node = root.get_node("Events")
	prog.reset()
	regions.reset()
	var unlocked: Array = []
	events.skill_unlocked.connect(func(id: StringName) -> void: unlocked.append(id))

	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80, 1, 80)
	shape.shape = box
	shape.position = Vector3(0, -0.5, 0)
	floor_body.add_child(shape)
	root.add_child(floor_body)

	var player: Node = (load(PLAYER_PATH) as PackedScene).instantiate()
	root.add_child(player)
	player.global_position = Vector3(0, 0.05, 0)
	await _frames(5)

	# --- Setup and locks ---
	var skills: Node = player.get_node_or_null(^"PlayerSkills")
	_check("player got PlayerSkills", skills != null)
	if skills == null:
		_finish()
		return
	var ids: Array = skills.skills.map(func(s: SkillData) -> StringName: return s.id)
	_check("slots 1-3: cache_dash, ping, defrag_sweep", ids.slice(0, 3) == [&"cache_dash", &"ping", &"defrag_sweep"])
	var dash: SkillData = skills.skills[0]
	var ping: SkillData = skills.skills[1]
	var sweep: SkillData = skills.skills[2]
	_check("cooldowns 4 / 8 / 6 s", is_equal_approx(dash.cooldown, 4.0) \
		and is_equal_approx(ping.cooldown, 8.0) and is_equal_approx(sweep.cooldown, 6.0))
	_check("regions memory / network / storage", dash.unlock_region == &"memory" \
		and ping.unlock_region == &"network" and sweep.unlock_region == &"storage")
	_check("one effect node per skill", skills.has_node(^"CacheDash") and skills.has_node(^"Ping") \
		and skills.has_node(^"DefragSweep"))

	var refused: Array = []
	skills.skill_refused.connect(func(s: SkillData, why: StringName) -> void: refused.append([s.id, why]))
	_check("all locked at start", [dash, ping, sweep].all(
		func(s: SkillData) -> bool: return skills.refusal(s) == &"locked"))
	_tap(&"skill_1")
	_check("skill_1 while locked: refused (locked)", refused.back() == [&"cache_dash", &"locked"])

	# --- Unlock by region repair, message after the delay ---
	_check("default message delay 3 s", is_equal_approx(prog.skill_message_delay, 3.0))
	var delay: float = prog.skill_message_delay
	prog.skill_message_delay = 0.2
	events.region_repaired.emit(&"memory")
	_check("memory repaired: Cache Dash unlocked, the rest locked",
		prog.is_skill_unlocked(dash) and not prog.is_skill_unlocked(ping) and not prog.is_skill_unlocked(sweep))
	_check("no level needed (level 1, required 0)", prog.level <= 2 and dash.required_level == 0 \
		and ping.required_level == 0 and sweep.required_level == 0)
	_check("message waits for the delay", unlocked.is_empty())
	await create_timer(0.35).timeout
	_check("then skill_unlocked(cache_dash) once", unlocked == [&"cache_dash"])
	prog.skill_message_delay = delay

	# --- Cache Dash ---
	var d1: Node = _dummy(Vector3(0, 0, 2.0))
	var d2: Node = _dummy(Vector3(0, 0, 4.0))
	await _frames(5)
	var start: Vector3 = player.global_position
	var hp_before: int = player.health.current_hp
	var used: Array = []
	skills.skill_used.connect(func(s: SkillData) -> void: used.append(s.id))
	_tap(&"skill_1")
	await _frames(1)
	_check("skill_1 fires Cache Dash", used == [&"cache_dash"])
	_check("dash: passes through the enemy layer",
		not player.get_collision_mask_value(ENEMY_LAYER))
	await _frames(5)
	_check("dash: untouchable (10 damage ignored)", not player.health.take_damage(10) \
		and player.health.current_hp == hp_before)
	await create_timer(0.5).timeout
	var moved: float = Vector2(player.global_position.x - start.x, player.global_position.z - start.z).length()
	_check("dash: about 6 m (%.2f)" % moved, moved > 5.4 and moved < 6.6)
	_check("dash: forward, through both dummies", player.global_position.z > 4.5)
	_check("dash: both dummies hit once for 15 (%d/%d, %d/%d)" % [d1.hits, d1.last_damage, d2.hits, d2.last_damage],
		d1.hits == 1 and d1.last_damage == 15 and d2.hits == 1 and d2.last_damage == 15)
	_check("dash: collides with enemies again", player.get_collision_mask_value(ENEMY_LAYER))
	_check("dash: on cooldown (%.2f s left)" % skills.cooldown_left(dash),
		skills.refusal(dash) == &"cooldown" and skills.cooldown_left(dash) > 3.0)
	_tap(&"skill_1")
	_check("skill_1 on cooldown: refused", refused.back() == [&"cache_dash", &"cooldown"] and used.size() == 1)
	d1.queue_free()
	d2.queue_free()

	# --- Busy: attacking ---
	events.region_repaired.emit(&"network")
	_check("network repaired: Ping unlocked", prog.is_skill_unlocked(ping))
	_tap(&"attack_light")
	await _frames(2)
	var state: StringName = player.state_machine.get_current_name()
	_check("attacking: Ping refused (busy) [%s]" % state, skills.refusal(ping) == &"busy")
	_check("busy press does not start the cooldown", not skills.try_use(ping) \
		and skills.cooldown_left(ping) == 0.0)
	await create_timer(1.2).timeout

	# --- Ping ---
	prog.add_bonus(StatBlock.Stat.POWER)  # Power must not raise Ping's 1 damage
	prog.add_bonus(StatBlock.Stat.POWER)
	prog.add_bonus(StatBlock.Stat.POWER)
	var at: Vector3 = player.global_position
	var near: Node = _dummy(at + Vector3(4.5, 0, 0))
	var far: Node = _dummy(at + Vector3(-8.0, 0, 0))
	await _frames(5)
	_check("Ping ready after the attack", skills.refusal(ping) == &"")
	_tap(&"skill_2")
	await create_timer(0.4).timeout
	_check("ping: dummy at 4.5 m hit for 1 (%d/%d)" % [near.hits, near.last_damage],
		near.hits == 1 and near.last_damage == 1)
	_check("ping: dummy at 8 m untouched", far.hits == 0)
	# Ping glows TakedownTarget.visual, which is the dummy's Mesh node.
	var near_mesh: Node = near.get_node(^"Mesh")
	var far_mesh: Node = far.get_node(^"Mesh")
	var glow: StandardMaterial3D = near_mesh.get_meta(HitFlash.OVERLAY_META) \
		if near_mesh.has_meta(HitFlash.OVERLAY_META) else null
	await create_timer(1.0).timeout
	_check("ping: hit dummy still glows after 1 s", glow != null and glow.albedo_color.a > 0.2)
	_check("ping: far dummy does not glow", not far_mesh.has_meta(HitFlash.OVERLAY_META))
	_check("ping: on cooldown (%.2f s left)" % skills.cooldown_left(ping), skills.cooldown_left(ping) > 6.0)
	near.queue_free()
	far.queue_free()

	# --- Defrag Sweep (Power 3: 20 x 1.24 = 24.8 -> 25) ---
	events.region_repaired.emit(&"storage")
	at = player.global_position
	var inside: Node = _dummy(at + Vector3(2.0, 0, 0))
	var behind: Node = _dummy(at + Vector3(-2.0, 0, 0))
	var outside: Node = _dummy(at + Vector3(0, 0, -4.5))
	await _frames(5)
	_tap(&"skill_3")
	await create_timer(0.6).timeout
	_check("sweep: both sides hit once for 25 (%d/%d, %d/%d)" % [inside.hits, inside.last_damage,
		behind.hits, behind.last_damage], inside.hits == 1 and inside.last_damage == 25 \
		and behind.hits == 1 and behind.last_damage == 25)
	_check("sweep: dummy at 4.5 m untouched", outside.hits == 0)
	_check("sweep: on cooldown (%.2f s left)" % skills.cooldown_left(sweep), skills.cooldown_left(sweep) > 4.5)
	inside.queue_free()
	behind.queue_free()
	outside.queue_free()

	# --- Cooldown ends ---
	var ready_ids: Array = []
	skills.skill_ready.connect(func(s: SkillData) -> void: ready_ids.append(s.id))
	var t0 := Time.get_ticks_msec()
	while not ready_ids.has(&"cache_dash") and Time.get_ticks_msec() - t0 < 5000:
		await physics_frame
	_check("Cache Dash ready again after 4 s", ready_ids.has(&"cache_dash") \
		and skills.refusal(dash) == &"")

	# --- Busy: dead ---
	player.health.kill()
	await _frames(2)
	_check("dead: every skill refused (busy)", skills.refusal(dash) == &"busy")
	_tap(&"skill_1")
	_check("dead: skill_1 does nothing", refused.back() == [&"cache_dash", &"busy"])

	# --- Unlocks survive death, new game locks them ---
	_check("dying keeps the unlocks", prog.is_skill_unlocked(dash) and prog.is_skill_unlocked(sweep))
	regions.reset()
	_check("RegionState reset locks them again", not prog.is_skill_unlocked(dash))

	player.queue_free()
	floor_body.queue_free()
	prog.reset()
	await _frames(2)
	_finish()


func _finish() -> void:
	print("DONE failures=%d" % failures)
	quit(1 if failures > 0 else 0)
