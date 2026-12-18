extends SceneTree
## Boss difficulty test (9.6, x 18 Dec 2026: B6a). Two bots fight the real Virus boss in the
## real Core arena, start to end, several times each:
##   - the perfect bot dodges every wind-up 0.1 s before the hit lands;
##   - the late bot dodges 0.3 s after a warning appears (a human reaction), whatever its length.
## Targets: the perfect bot wins every fight, the late bot 60-80 %, a fight lasts 90-150 s.
## Fights are not exactly repeatable (physics and the walk map), so 20 late fights measure
## the rate within about 10 %: the check takes 45-85 %. The length is the late bot's (a
## human): the perfect bot never waits and attacks every free moment, so it ends sooner.
## Result on 18 Dec 2026 (boss HP 1000, swing 7, three runs): perfect 4/4 each, late 12, 14
## and 15 of 20, late median 97-103 s. Tune with the boss's files, not BOSS_HP: that one
## only changes the health node and gave rates the real files did not repeat.
## Both bots play the same way otherwise: stay at sword range and keep attacking, step out
## of glitch zones, kill Bugs that come close, change weapon when the boss has learned the
## one in use (the bar says so). Hits use the weapons' real attack data (no level bonus).
##
## A fight is two minutes of game time, so the test runs itself again with --fixed-fps 60:
## frames then come as fast as the machine allows. Real-millisecond i-frames would be wrong
## at that speed, so the bot's own health counts its i-frames in game time (BotHealth).
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_boss_difficulty.gd
## Prints PASS/FAIL per check and one line per fight; exits with 1 if anything failed.

const SELF := "res://tools/tests/test_boss_difficulty.gd"
const CHILD_ARG := "--fixed-fps-child"
const WORLD_PATH := "res://world/world.tscn"
const NAV := preload("res://world/navigation/world_navigation.tscn")
const CORE := "Navigation/Core"
const EXPECTED_CHECKS := 4
const TICK := 1.0 / 60.0

## Fights per bot and the dodge delay of each (seconds after "0.1 s before the hit").
const RUNS := {&"perfect": 4, &"late": 20}
const LATE := {&"perfect": 0.0, &"late": 0.0}
## The late bot reacts this long after a warning appears, whatever its length (B6: a
## human reaction time), instead of at the last moment.
const REACTION := {&"late": 0.3}
## A fight that is not over after this many game seconds counts as lost.
const MAX_FIGHT := 300.0

## Player numbers (player.tscn / player.gd defaults).
const PLAYER_HP := 100
const HURT_IFRAMES := 0.5
## Where the bot stands while it fights: inside the sword's reach of the boss's body.
const FIGHT_DISTANCE := 3.0
const ATTACK_REACH := 3.6
const BUG_REACH := 2.5
## A Bug bites this long after it starts its Attack state (bug AttackData active_start).
const BUG_WINDUP := 0.35
## Game seconds a takedown keeps the bot busy (a short execute beat).
const TAKEDOWN_TIME := 1.0
## Glitch zone radius plus the bot's.
const ZONE_RADIUS := 2.5

var boss_scene: PackedScene
var world: Node3D
var nav: Node3D
var map: RID
var failures := 0
var debug := OS.get_environment("BOSS_DEBUG") != ""
var checks := 0

var bot: CharacterBody3D
var bot_health: Node
var bot_hitbox: Area3D
var combat: Node
var weapons: Array[Resource] = []
var player_numbers := {}


func _init() -> void:
	if CHILD_ARG not in OS.get_cmdline_user_args():
		_run_child.call_deferred()
	else:
		_run.call_deferred()


## Runs this test again with --fixed-fps 60 and passes its output and exit code on.
func _run_child() -> void:
	var output: Array = []
	var args := ["--headless", "--fixed-fps", "60", "--path", ProjectSettings.globalize_path("res://"),
		"--script", SELF, "--", CHILD_ARG]
	var code := OS.execute(OS.get_executable_path(), args, output, true)
	for chunk: String in output:
		for line in chunk.split("\n"):
			if line.begins_with("PASS") or line.begins_with("FAIL") or line.begins_with("FIGHT") \
					or line.begins_with("RESULT") or line.contains("SCRIPT ERROR") or line.contains("ERROR:"):
				print(line)
	quit(code)


func _run() -> void:
	boss_scene = load("res://enemies/virus_boss/virus_boss.tscn")
	world = (load(WORLD_PATH) as PackedScene).instantiate() as Node3D
	world.get_node(CORE + "/Arena").free()
	world.get_node(CORE + "/VirusBoss").free()
	root.add_child(world)
	nav = NAV.instantiate() as Node3D
	root.add_child(nav)
	map = (nav.get_node("Main") as NavigationRegion3D).get_navigation_map()
	# The other regions' enemies would only slow the run down.
	for enemy in get_nodes_in_group(&"enemy"):
		enemy.free()
	_read_player_numbers()
	_make_bot()
	await _settle()

	if OS.get_environment("BOSS_SWEEP") != "":
		await _sweep(OS.get_environment("BOSS_SWEEP").split(","))
		return

	var results := {}
	for kind: StringName in RUNS:
		results[kind] = []
		for i in RUNS[kind]:
			var r: Dictionary = await _fight(kind, 1000 + i * 17)
			results[kind].append(r)
			print("FIGHT %s #%d: %s in %.0f s, bot HP %d, boss HP %d, phase %d" % [kind, i + 1,
				"won" if r.won else "lost", r.seconds, r.bot_hp, r.boss_hp, r.phase])

	var perfect_wins := _wins(results[&"perfect"])
	var late_wins := _wins(results[&"late"])
	var late_rate := float(late_wins) / RUNS[&"late"]
	_check("perfect bot wins every fight (%d/%d)" % [perfect_wins, RUNS[&"perfect"]],
		perfect_wins == RUNS[&"perfect"])
	_check("late bot wins 45-85 %% (%d/%d, target 60-80)" % [late_wins, RUNS[&"late"]],
		late_rate >= 0.45 and late_rate <= 0.85)
	var times: Array[float] = []
	for r: Dictionary in results[&"late"]:
		if r.won:
			times.append(r.seconds)
	times.sort()
	var median := times[times.size() / 2] if not times.is_empty() else 0.0
	_check("a fight the late bot wins lasts 90-150 s (median %.0f s)" % median, median >= 90.0 and median <= 150.0)
	_check("all %d checks ran (got %d)" % [EXPECTED_CHECKS, checks + 1], checks + 1 == EXPECTED_CHECKS)
	print("RESULT: ", "OK" if failures == 0 else "%d FAILED" % failures)
	quit(1 if failures > 0 else 0)


func _check(label: String, ok: bool) -> void:
	checks += 1
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failures += 1


## Tuning aid, not a check: BOSS_SWEEP="0,0.1,0.2" prints the win rate per dodge delay.
func _sweep(delays: PackedStringArray) -> void:
	for d in delays:
		var won := 0
		var times: Array = []
		var n := int(OS.get_environment("BOSS_SWEEP_RUNS")) if OS.get_environment("BOSS_SWEEP_RUNS") != "" else 6
		for i in n:
			var r: Dictionary = await _fight(StringName(d), 1000 + i * 17)
			print("  run %d %s %.0fs boss %d taken %s" % [i, "won" if r.won else "lost", r.seconds, r.boss_hp, r.taken])
			if r.won:
				won += 1
				times.append(r.seconds)
		print("SWEEP late %s s: %d/%d won, times %s" % [d, won, n, times])
	quit(0)


static func _wins(list: Array) -> int:
	var n := 0
	for r: Dictionary in list:
		if r.won:
			n += 1
	return n


## One fight from the arena's entry to a death or the time limit.
func _fight(kind: StringName, seed_value: int) -> Dictionary:
	var boss: Node3D = boss_scene.instantiate()
	var spawn := world.get_node(CORE + "/Markers/BossSpawn") as Node3D
	boss.transform = spawn.global_transform
	root.add_child(boss)
	boss.tactics._rng.seed = seed_value
	boss.spawner._rng.seed = seed_value
	if OS.get_environment("BOSS_HP") != "":
		boss.health.max_hp = int(OS.get_environment("BOSS_HP"))
		boss.health.current_hp = boss.health.max_hp
	if OS.get_environment("BOSS_SWING") != "":
		boss.data.attack.damage = int(OS.get_environment("BOSS_SWING"))
		boss.restore_swing()
	if OS.get_environment("BOSS_SUMMON") != "":
		boss.spawner.summon_count = int(OS.get_environment("BOSS_SUMMON"))
	await physics_frame
	bot_health.reset()
	bot_health.iframes_left = 0.0
	bot.velocity = Vector3.ZERO
	bot.global_position = boss.global_position + Vector3(0, 0.2, 8)
	await physics_frame
	boss.start_fight()

	var brain := BotBrain.new()
	var taken := {}
	root.get_node("Events").hit_landed.connect(func(hb: Node, hurt: Node, _dead: bool) -> void:
		if hurt.get_parent() == bot:
			var key := "%s/%s" % ["Boss" if hb.owner == boss else ("Zone" if hb.owner and String(hb.owner.name).contains("Zone") or hb.get_parent().name.contains("Zone") else "Bug"), hb.name]
			if hb.owner == boss:
				key = "Boss/%s" % boss.state_machine.get_current_name()
			taken[key] = taken.get(key, 0) + hb.damage)
	if debug:
		boss.state_machine.state_changed.connect(func(a: Variant, c: Variant = null) -> void:
			print("  state t=%.2f %s %s hb=%s" % [Engine.get_physics_frames() * TICK, a, c, boss.hitbox.is_active()]))
		root.get_node("Events").hit_landed.connect(func(hb: Node, hurt: Node, _dead: bool) -> void:
			if hurt.get_parent() == bot:
				print("  hit t=%.2f hp=%d by %s/%s boss=%s d=%.1f dodging=%.2f" % [brain.clock,
					bot_health.current_hp, hb.owner.name if hb.owner else hb.get_parent().name, hb.name,
					boss.state_machine.get_current_name(), bot.global_position.distance_to(boss.global_position), brain.dodging] + " mt=%s mon=%s" % [boss.state_machine.get_node("Melee").get("_time"), boss.hitbox.monitorable]))
	if kind in REACTION:
		brain.reaction = REACTION[kind]
	elif String(kind).begins_with("r"):
		brain.reaction = float(String(kind).substr(1))
	else:
		brain.late = LATE[kind] if kind in LATE else float(kind)
	var frames := 0
	var max_frames := int(MAX_FIGHT / TICK)
	while brain.clock < MAX_FIGHT and frames < max_frames * 4 and not boss.health.is_dead() and not bot_health.is_dead():
		_step(brain, boss)
		await physics_frame
		frames += 1
	var r := {"taken": taken, "won": boss.health.is_dead(), "seconds": brain.clock, "bot_hp": bot_health.current_hp,
		"boss_hp": boss.health.current_hp, "phase": boss.phases.phase}
	boss.spawner.clear()
	boss.free()
	for enemy in get_nodes_in_group(&"enemy"):
		enemy.queue_free()
	await physics_frame
	return r


## What a bot remembers between frames.
class BotBrain:
	var late: float = 0.0
	## Above 0: dodges this long after a warning appears, whatever its length (a reaction).
	var reaction: float = 0.0
	var tell_was: bool = false
	## Planned dodges: [game seconds left, kind, where the hit comes from].
	var plans: Array = []
	var dodge_kind: StringName = &""
	var dodging: float = 0.0
	var dodge_dir: Vector3 = Vector3.ZERO
	var dodge_cooldown: float = 0.0
	var side: float = 1.0
	var attack_wait: float = 0.0
	var chain_step: int = 0
	var weapon: int = 0
	## Bugs seen in their Attack state last frame (a new one is a wind-up to dodge).
	var bugs_attacking: Array = []
	var boss_state: StringName = &""
	## Game seconds since the fight started.
	var clock: float = 0.0
	var dodge_from: Vector3 = Vector3.ZERO

	## A wind-up of `windup` seconds started: dodge 0.1 s before the hit (plus `late`).
	func plan(windup: float, kind: StringName, from: Vector3, source: StringName) -> void:
		var wait := reaction if reaction > 0.0 else windup - 0.1 + late
		plans.append([maxf(wait, 0.0), kind, from, source])

	## Counts the plans down; returns the dodge to make now (empty: none). One dodge covers
	## every hit inside its i-frames. A Bug bite is let through when a boss hit (twice the
	## damage) comes before the dodge is ready again: that is what a careful player does.
	func due(delta: float, iframes: float, cooldown: float) -> Array:
		var now: Array = []
		for p: Array in plans:
			p[0] -= delta
			if p[0] < 0.0 and (now.is_empty() or now[1] == &"ring"):
				now = p
		if now.is_empty():
			return now
		for p: Array in plans:
			if p != now and now[3] == &"bug" and p[3] == &"boss" and p[0] < cooldown:
				plans.erase(now)
				return []
		plans = plans.filter(func(p: Array) -> bool: return p[0] > iframes - 0.1)
		return now


## One frame of the bot: plan dodges from the boss's warnings, dodge, step out of zones,
## walk to sword range, hit the nearest Bug or the boss.
func _step(b: BotBrain, boss: Node3D) -> void:
	# Hit stop and slow motion (GameTime) last real milliseconds, and this run goes faster
	# than real time by however fast the machine is: left on, they made the result swing
	# with the CPU load (2/12 alone, 7/12 with two other runs beside it). They slow both
	# sides alike, so the test simply turns them off.
	var game_time := root.get_node("GameTime")
	if game_time.is_slowed():
		game_time.clear()
	var dt := TICK * Engine.time_scale
	b.clock += dt
	var dodge_iframes: float = player_numbers.dodge_iframes
	var dodge_time: float = player_numbers.dodge_duration
	# Shift makes the boss untouchable for shift_time real milliseconds (HealthComponent).
	# The test runs faster than real time, so end that window with the Shift state, as in play.
	if b.boss_state == &"Shift" and boss.state_machine.get_current_name() != &"Shift":
		boss.health.set("_invulnerable_until_ms", 0)
	b.boss_state = boss.state_machine.get_current_name()
	var showing: bool = boss.tell.is_showing()
	if showing and not b.tell_was:
		# A wind-up started: the hit lands when the tell runs out.
		var length: float = boss.tell.get("_length")
		b.plan(length, boss.ground_tell.showing(), boss.global_position, &"boss")
		if debug:
			print("  tell t=%.2f len=%.2f %s" % [b.clock, length, boss.state_machine.get_current_name()])
	b.tell_was = showing
	# Bugs show their bite as a wind-up too (Attack state, hit at active_start).
	var attacking: Array = []
	for m: Variant in boss.spawner.minions:
		if not is_instance_valid(m):
			continue
		var bug := m as Node3D
		if bug.state_machine != null and bug.state_machine.get_current_name() == &"Attack":
			attacking.append(bug)
			if bug not in b.bugs_attacking:
				b.plan(BUG_WINDUP, &"ring", bug.global_position, &"bug")
				if debug:
					print("  bite t=%.2f %s d=%.1f" % [b.clock, bug.name, bug.global_position.distance_to(bot.global_position)])
	b.bugs_attacking = attacking
	b.dodge_cooldown = maxf(b.dodge_cooldown - dt, 0.0)
	b.attack_wait = maxf(b.attack_wait - dt, 0.0)

	var to_boss := boss.global_position - bot.global_position
	to_boss.y = 0.0
	var distance := to_boss.length()
	var away := -to_boss.normalized() if distance > 0.01 else Vector3.BACK
	var boss_striking: bool = boss.hitbox.is_active() or boss.pulse_hitbox.is_active() or showing

	var due: Array = b.due(dt, dodge_iframes, player_numbers.dodge_cooldown)
	if debug and not due.is_empty():
		print("  dodge t=%.2f %s cd=%.2f" % [b.clock, due[1], b.dodge_cooldown])
	if not due.is_empty() and b.dodge_cooldown <= 0.0:
		b.dodge_kind = due[1]
		b.dodge_from = due[2]
		if true:
			# Rings and pulses: away from the boss; swings and lunges: sideways out of the line.
			# The reaction bot dodges early, while the boss still turns after it: a sideways
			# step would be followed, so it backs out of reach instead.
			var from := bot.global_position - b.dodge_from
			from.y = 0.0
			if b.dodge_kind == &"ring" or b.reaction > 0.0:
				b.dodge_dir = from.normalized() if from.length() > 0.01 else away
			else:
				b.side = -b.side
				b.dodge_dir = away.cross(Vector3.UP) * b.side
			b.dodging = dodge_time
			b.dodge_cooldown = player_numbers.dodge_cooldown
			bot_health.make_invulnerable(dodge_iframes)
			# The real player's dodges are counted by VirusHabits through its StateMachine.
			boss.habits.note_dodge(boss.habits.side_of(b.dodge_dir, bot.global_position))

	var move := Vector3.ZERO
	var speed: float = player_numbers.max_speed
	if b.dodging > 0.0:
		b.dodging -= dt
		move = b.dodge_dir
		speed = player_numbers.dodge_distance / dodge_time
	else:
		var zone := _zone_at(boss, bot.global_position)
		if zone != null:
			var out := bot.global_position - zone.global_position
			out.y = 0.0
			move = out.normalized() if out.length() > 0.01 else away
		elif distance > FIGHT_DISTANCE + 0.3 and not boss_striking:
			move = to_boss.normalized()
			if _zone_at(boss, bot.global_position + move * 1.0) != null:
				move = Vector3.ZERO  # wait until the zone is gone rather than walk in
		elif distance < FIGHT_DISTANCE - 0.5:
			move = away
		_attack(b, boss, distance)

	bot.velocity.x = move.x * speed
	bot.velocity.z = move.z * speed
	bot.velocity.y -= 19.6 * dt
	bot.move_and_slide()
	if bot.is_on_floor():
		bot.velocity.y = 0.0
	bot_health.tick(dt)
	if debug and Engine.get_physics_frames() % 120 == 0:
		print("  pos t=%.2f d=%.1f boss=%s striking=%s zone=%s hp=%d/%d" % [Engine.get_physics_frames() * TICK, distance,
			boss.state_machine.get_current_name(), boss_striking, _zone_at(boss, bot.global_position) != null,
			bot_health.current_hp, boss.health.current_hp])


func _attack(b: BotBrain, boss: Node3D, distance: float) -> void:
	if b.attack_wait > 0.0:
		return
	var target: Area3D = null
	var bug := _nearest_bug(boss)
	if bug != null:
		# A Bug at low HP opens a takedown window (4.14): the player presses E and it dies.
		var takedown := bug.get_node_or_null("TakedownTarget")
		if takedown != null and takedown.is_open():
			# What PlayerTakedown does on E: lock the target, then the killing blow.
			takedown.begin()
			takedown.finish(1.0, bot.global_position)
			b.attack_wait = TAKEDOWN_TIME
			return
	if bug != null:
		target = bug.get_node("Hurtbox") as Area3D
	elif distance <= ATTACK_REACH and boss.state_machine.get_current_name() not in [&"Shift", &"Dormant", &"Dead"]:
		target = boss.hurtbox
	if target == null:
		return
	# Change weapon once the boss has learned the one in use (the bar shows it).
	var weapon: Resource = weapons[b.weapon]
	if boss.habits.learned_weapon == weapon.id:
		b.weapon = 1 - b.weapon
		b.chain_step = 0
		weapon = weapons[b.weapon]
	var attack: Resource = weapon.chain[b.chain_step % weapon.chain.size()]
	b.chain_step += 1
	combat.current = attack
	bot_hitbox.damage = attack.damage
	var before: int = target.health.current_hp
	target._on_area_entered(bot_hitbox)
	if debug and boss.phases.phase >= 2:
		print("  atk inv=%s reach=%s scr=%s t=%.2f %s w=%s dmg=%d hp %d->%d" % [target.health._is_invulnerable(), bot_hitbox.reaches(target.global_position), target.get_script().resource_path, Engine.get_physics_frames() * TICK, target.owner.name,
			weapon.id, attack.damage, before, target.health.current_hp])
	b.attack_wait = attack.duration


func _nearest_bug(boss: Node3D) -> Node3D:
	boss.spawner.alive_minions()  # drops the dead ones from the list
	for bug: Node3D in boss.spawner.minions:
		if bug.global_position.distance_to(bot.global_position) <= BUG_REACH:
			return bug
	return null


func _zone_at(boss: Node3D, point: Vector3) -> Node3D:
	for z: Variant in boss.spawner.zones:
		if not is_instance_valid(z):
			continue
		var zone := z as Node3D
		var d := Vector2(zone.global_position.x - point.x, zone.global_position.z - point.z).length()
		if d < ZONE_RADIUS:
			return zone
	return null


func _read_player_numbers() -> void:
	var player_script: Script = load("res://player/player.gd")
	for key in ["max_speed", "dodge_distance", "dodge_duration", "dodge_iframes", "dodge_cooldown"]:
		player_numbers[key] = player_script.get_property_default_value(key)
	# Tuning aid: BOSS_DODGE_COOLDOWN / BOSS_DODGE_IFRAMES try other player numbers.
	if OS.get_environment("BOSS_DODGE_COOLDOWN") != "":
		player_numbers["dodge_cooldown"] = float(OS.get_environment("BOSS_DODGE_COOLDOWN"))
	if OS.get_environment("BOSS_DODGE_IFRAMES") != "":
		player_numbers["dodge_iframes"] = float(OS.get_environment("BOSS_DODGE_IFRAMES"))


## The bot: in the "player" group (the boss and the Bugs find it), a hurtbox like the
## player's, and a PlayerCombat with the blade and the cable so the boss can tell which
## weapon each hit came from.
func _make_bot() -> void:
	var body_script := GDScript.new()
	body_script.source_code = "extends CharacterBody3D\nvar combat: Node\nvar state_machine: Node\n"
	body_script.reload()
	bot = body_script.new()
	bot.add_to_group("player")
	bot.collision_layer = 2
	bot.collision_mask = 1
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 1.8
	var shape := CollisionShape3D.new()
	shape.shape = capsule
	shape.position.y = 0.9
	bot.add_child(shape)

	var health_script := GDScript.new()
	health_script.source_code = """extends "res://components/health_component.gd"
## Same as HealthComponent but its i-frames count game seconds (the test runs faster than real time).
var iframes_left := 0.0
var hurt_iframes := 0.5
func _is_invulnerable() -> bool:
	return iframes_left > 0.0
func take_damage(amount: int, source: Node = null) -> bool:
	if not super(amount, source):
		return false
	iframes_left = maxf(iframes_left, hurt_iframes)
	return true
func make_invulnerable(seconds: float) -> void:
	iframes_left = maxf(iframes_left, seconds)
func tick(delta: float) -> void:
	iframes_left = maxf(iframes_left - delta, 0.0)
"""
	health_script.reload()
	bot_health = health_script.new()
	bot_health.name = "HealthComponent"  # where VirusSpawner looks for the player's HP
	bot_health.max_hp = PLAYER_HP
	bot_health.invulnerable_time = 0.0
	bot_health.hurt_iframes = HURT_IFRAMES
	bot.add_child(bot_health)

	var hurtbox: Area3D = (load("res://components/hurtbox.gd") as Script).new()
	hurtbox.collision_layer = 64
	hurtbox.collision_mask = 32
	hurtbox.health = bot_health
	var hurt_shape := CollisionShape3D.new()
	hurt_shape.shape = capsule
	hurt_shape.position.y = 0.9
	hurtbox.add_child(hurt_shape)
	bot.add_child(hurtbox)

	combat = (load("res://player/player_combat.gd") as Script).new()
	combat.left_weapon = load("res://combat/weapons/kill_blade.tres")
	combat.right_weapon = load("res://combat/weapons/data_cable.tres")
	weapons = [combat.left_weapon, combat.right_weapon]
	bot.combat = combat
	bot_hitbox = (load("res://components/hitbox.gd") as Script).new()
	bot_hitbox.hit_stop = 0.0
	bot_hitbox.shake = 0.0
	bot.add_child(bot_hitbox)
	root.add_child(bot)
	bot_hitbox.owner = bot
	bot.global_position = _core_pos(Vector3(0, 0.2, -13))
	# Tuning aid: BOSS_ATTACK_GAP sets the Bugs' turn gap (the bot's CombatDirector, 5.x).
	if OS.get_environment("BOSS_ATTACK_GAP") != "":
		var director: Node = (load("res://ai/combat_director.gd") as GDScript).call("of", bot)
		director.attack_gap = float(OS.get_environment("BOSS_ATTACK_GAP"))


func _core_pos(local: Vector3) -> Vector3:
	return (world.get_node(CORE) as Node3D).global_transform * local


func _settle() -> void:
	var it := NavigationServer3D.map_get_iteration_id(map)
	var frames := 0
	while NavigationServer3D.map_get_iteration_id(map) == it and frames < 600:
		await physics_frame
		frames += 1
	for i in 30:
		await physics_frame
