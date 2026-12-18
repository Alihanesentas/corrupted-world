extends SceneTree
## Headless test for skills 4 and 5 (7.3 extension): slots 4/5 hold Firewall and Kill -9,
## locked until level 3 / level 5 (no region), the delayed skill_unlocked after the level
## up, cooldowns 12 / 25 s and the Events cooldown signals the HUD uses. Firewall: player
## untouchable for 2.5 s, enemies inside 1.8 m pushed (1 damage, not scaled by Power) more
## than once, a far one untouched. Kill -9: refused with no target (cooldown not started),
## hits only the nearest dummy in front for 40 x Power, executes a dummy at 30 % HP.
## Also the HUD skill bar text: locked, ready, cooling down.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_skills_4_5.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

const PLAYER_PATH := "res://player/player.tscn"
const DUMMY_PATH := "res://combat/training_dummy.tscn"
const BAR_PATH := "res://ui/hud/skill_bar.tscn"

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


## XP that takes the player from the current level up to `target`.
func _xp_to(prog: Node, target: int) -> int:
	var total := 0
	for lv in range(prog.level, target):
		total += prog.xp_to_next(lv)
	return total - prog.xp


func _run() -> void:
	var prog: Node = root.get_node("Progression")
	var regions: Node = root.get_node("RegionState")
	var events: Node = root.get_node("Events")
	prog.reset()
	regions.reset()
	var unlocked: Array = []
	events.skill_unlocked.connect(func(id: StringName) -> void: unlocked.append(id))
	var cooling: Array = []
	events.skill_cooldown_started.connect(func(id: StringName, s: float) -> void: cooling.append([id, s]))

	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80, 1, 80)
	shape.shape = box
	shape.position = Vector3(0, -0.5, 0)
	floor_body.add_child(shape)
	root.add_child(floor_body)

	var bar: Node = (load(BAR_PATH) as PackedScene).instantiate()
	root.add_child(bar)

	var player: Node = (load(PLAYER_PATH) as PackedScene).instantiate()
	root.add_child(player)
	player.global_position = Vector3(0, 0.05, 0)
	await _frames(5)

	# --- Slots and locks ---
	var skills: Node = player.get_node_or_null(^"PlayerSkills")
	_check("player got PlayerSkills", skills != null)
	if skills == null:
		_finish()
		return
	var ids: Array = skills.skills.map(func(s: SkillData) -> StringName: return s.id)
	_check("five slots, 4 = firewall, 5 = kill_nine %s" % [ids],
		ids.size() == 5 and ids[3] == &"firewall" and ids[4] == &"kill_nine")
	var firewall: SkillData = skills.skills[3]
	var kill: SkillData = skills.skills[4]
	_check("cooldowns 12 / 25 s", is_equal_approx(firewall.cooldown, 12.0) and is_equal_approx(kill.cooldown, 25.0))
	_check("no region, levels 3 / 5", firewall.unlock_region == &"" and kill.unlock_region == &"" \
		and firewall.required_level == 3 and kill.required_level == 5)
	_check("effect nodes Firewall and KillNine", skills.has_node(^"Firewall") and skills.has_node(^"KillNine"))
	_check("skill_4 / skill_5 input actions", InputMap.has_action(&"skill_4") and InputMap.has_action(&"skill_5"))
	_check("both locked at level 1", skills.refusal(firewall) == &"locked" and skills.refusal(kill) == &"locked")
	_check("bar: slot 4 locked text '%s'" % bar.slot_text(3), bar.slot_text(3) == "[4 ----]")

	# --- Level 3 opens Firewall, after the message delay ---
	var delay: float = prog.skill_message_delay
	prog.skill_message_delay = 0.2
	prog.add_xp(_xp_to(prog, 3))
	_check("level 3 reached (%d)" % prog.level, prog.level == 3)
	_check("Firewall unlocked, Kill -9 still locked",
		prog.is_skill_unlocked(firewall) and not prog.is_skill_unlocked(kill))
	_check("message waits for the delay", unlocked.is_empty())
	await create_timer(0.35).timeout
	_check("then skill_unlocked(firewall) once %s" % [unlocked], unlocked == [&"firewall"])
	_check("bar: slot 4 ready text '%s'" % bar.slot_text(3), bar.slot_text(3) == "[4 FIREWALL]")

	# --- Firewall ---
	prog.add_bonus(StatBlock.Stat.POWER)  # Power must not raise the push's 1 damage
	var at: Vector3 = player.global_position
	var near: Node = _dummy(at + Vector3(1.2, 0, 0))
	var far: Node = _dummy(at + Vector3(-4.0, 0, 0))
	await _frames(5)
	var hp_before: int = player.health.current_hp
	_tap(&"skill_4")
	await _frames(3)
	_check("skill_4 fires Firewall", skills.cooldown_left(firewall) > 11.0)
	_check("cooldown signal (firewall, 12) %s" % [cooling], cooling.size() == 1 \
		and cooling[0][0] == &"firewall" and is_equal_approx(cooling[0][1], 12.0))
	_check("firewall: untouchable (10 damage ignored)", not player.health.take_damage(10) \
		and player.health.current_hp == hp_before)
	await create_timer(1.3).timeout
	_check("firewall: near dummy pushed more than once for 1 (%d/%d)" % [near.hits, near.last_damage],
		near.hits >= 2 and near.last_damage == 1)
	_check("firewall: far dummy untouched", far.hits == 0)
	_check("firewall: still up at 1.3 s", skills.get_node(^"Firewall").is_up())
	await create_timer(1.6).timeout
	_check("firewall: down after 2.5 s", not skills.get_node(^"Firewall").is_up())
	var hits_after: int = near.hits
	await create_timer(0.6).timeout
	_check("firewall: no pushes once down", near.hits == hits_after)
	_check("firewall: player can be hurt again", player.health.take_damage(1))
	_check("bar: slot 4 counts down '%s'" % bar.slot_text(3), bar.slot_text(3).begins_with("[4 FIREWALL ") \
		and bar.slot_text(3) != "[4 FIREWALL]")
	near.queue_free()
	far.queue_free()
	await _frames(3)

	# --- Level 5 opens Kill -9 ---
	prog.add_xp(_xp_to(prog, 5))
	await create_timer(0.35).timeout
	_check("level 5: Kill -9 unlocked and announced %s" % [unlocked],
		prog.is_skill_unlocked(kill) and unlocked.back() == &"kill_nine")
	prog.skill_message_delay = delay

	# --- Kill -9: no target ---
	var refused: Array = []
	skills.skill_refused.connect(func(s: SkillData, why: StringName) -> void: refused.append([s.id, why]))
	_tap(&"skill_5")
	_check("no enemy in front: refused (no_target)", refused.back() == [&"kill_nine", &"no_target"])
	_check("no_target does not start the cooldown", skills.cooldown_left(kill) == 0.0)

	# --- Kill -9: nearest in front only ---
	# The player faces the mouse aim; in a headless test the aim falls back to the body's facing.
	var facing: Vector3 = player.combat.aim_direction_free()
	facing.y = 0.0
	facing = facing.normalized()
	at = player.global_position
	var side := facing.cross(Vector3.UP)
	var front: Node = _dummy(at + facing * 2.0)
	var front_far: Node = _dummy(at + facing * 2.8 + side * 0.4)
	var behind: Node = _dummy(at - facing * 1.5)
	await _frames(5)
	_tap(&"skill_5")
	await create_timer(0.3).timeout
	# Power 1: 40 x 1.08 = 43.2 -> 43
	var expected: int = prog.stats.scale_damage(40)
	_check("kill -9: nearest front dummy hit for %d (%d/%d)" % [expected, front.hits, front.last_damage],
		front.hits == 1 and front.last_damage == expected)
	_check("kill -9: farther front dummy untouched", front_far.hits == 0)
	_check("kill -9: dummy behind untouched", behind.hits == 0)
	_check("kill -9: on cooldown (%.1f s left)" % skills.cooldown_left(kill), skills.cooldown_left(kill) > 23.0)
	_check("kill -9: not an execution at full HP", not skills.get_node(^"KillNine").executed)
	front_far.queue_free()
	behind.queue_free()

	# --- Kill -9: execution at 30 % ---
	skills._cooldowns.erase(&"kill_nine")  # test only: skip the 25 s wait
	await create_timer(1.6).timeout  # the dummy stands back up at full HP
	front.health.current_hp = 30
	var killed: Array = []
	events.hit_landed.connect(func(_hb, _hu, dead: bool) -> void: killed.append(dead))
	_tap(&"skill_5")
	await create_timer(0.3).timeout
	_check("kill -9: 30 / 100 dummy executed", skills.get_node(^"KillNine").executed \
		and killed.size() == 1 and killed[0] == true)
	front.queue_free()

	player.queue_free()
	bar.queue_free()
	floor_body.queue_free()
	prog.reset()
	regions.reset()
	await _frames(2)
	_finish()


func _finish() -> void:
	print("DONE failures=%d" % failures)
	quit(1 if failures > 0 else 0)
