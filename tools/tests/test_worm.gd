extends SceneTree
## Headless test for the Worm swarm (5.5) on the real map with a stand-in player (body, Hurtbox,
## HealthComponent): wandering around home, noticing and closing in, places in the ring, one
## bite at a time, running home on low HP, losing the player and searching, alarms between Worms
## and Bugs, a player it cannot reach (closed gate), a hit from out of sight, death, a takedown
## kill (4.14) and the ring after it, a lone Worm.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_worm.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

## Loaded at run time, not preloaded: the world holds Interactables, whose script needs
## the Events autoload (architecture.md, tests).
const WORLD_PATH := "res://world/world.tscn"
const NAV := preload("res://world/navigation/world_navigation.tscn")
## Every _check below; fewer means a script error skipped some.
const EXPECTED_CHECKS := 54
## Walking parts run four times faster than real time; bites at 1 (short hitbox windows).
const FAST := 4.0

## Loaded at run time: compiling them with this script would happen before the Events
## autoload exists (same as test_bug.gd).
var worm_scene: PackedScene
var bug_scene: PackedScene
var swarm_script: Script
var hurtbox_script: Script
var health_script: Script
var hitbox_script: Script
var events: Node

var failures := 0
var checks := 0
var world: Node3D
var nav: Node3D
var map: RID
var player: CharacterBody3D
var player_health: Node
var park: Vector3


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	events = get_root().get_node("Events")
	worm_scene = load("res://enemies/worm/worm.tscn")
	bug_scene = load("res://enemies/bug/bug.tscn")
	swarm_script = load("res://enemies/worm/worm_swarm.gd")
	hurtbox_script = load("res://components/hurtbox.gd")
	health_script = load("res://components/health_component.gd")
	hitbox_script = load("res://components/hitbox.gd")
	world = (load(WORLD_PATH) as PackedScene).instantiate() as Node3D
	root.add_child(world)
	nav = NAV.instantiate() as Node3D
	root.add_child(nav)
	map = (nav.get_node("Main") as NavigationRegion3D).get_navigation_map()
	park = (world.get_node("Navigation/Memory") as Node3D).global_position
	_make_player()
	await _settle()

	await _test_wander()
	await _test_fight_retreat_and_lose()
	await _test_alarms()
	await _test_unreachable()
	await _test_hit_from_out_of_sight()
	await _test_death()
	await _test_takedown()
	await _test_lone_worm()

	Engine.time_scale = 1.0
	_check("all %d checks ran (got %d)" % [EXPECTED_CHECKS, checks], checks == EXPECTED_CHECKS)
	print("RESULT: ", "OK" if failures == 0 else "%d FAILED" % failures)
	quit(1 if failures > 0 else 0)


func _check(label: String, ok: bool) -> void:
	checks += 1
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failures += 1


## A stand-in for the player: in the "player" group, can be bitten, has plenty of HP.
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
	player_health.max_hp = 1000
	player_health.invulnerable_time = 0.3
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
	player.global_position = park


## A swarm with its home at home and one Worm per entry of yaws (looking along that yaw),
## standing in a small circle. Returned dictionary: swarm, worms, states (per Worm, names in
## order), raised (alarms per Worm), searches (swarm_searching count), moves (wander_moved count).
## hold: the Worms stand still (no walking or turning) until _release(), so a test can put the
## player in front of one before they wander off and look elsewhere.
## takedown false: the Worms' TakedownTargets never open (threshold 0), so the other parts keep
## their own HP steps (Retreat at 5/20) and game speed; only _test_takedown turns it on.
func _make_swarm(home: Vector3, yaws: Array, hold: bool = false, takedown: bool = false) -> Dictionary:
	var swarm: Node3D = swarm_script.new()
	root.add_child(swarm)
	swarm.global_position = home
	var e := {"swarm": swarm, "worms": [], "states": {}, "raised": {}, "searches": [0], "moves": [0]}
	for i in yaws.size():
		var worm: CharacterBody3D = worm_scene.instantiate()
		if not takedown:
			worm.get_node("TakedownTarget").threshold = 0.0
		var angle := TAU * i / yaws.size()
		worm.position = Vector3(sin(angle), 0.0, cos(angle)) * (0.8 if yaws.size() > 1 else 0.0)
		worm.rotation.y = yaws[i]
		swarm.add_child(worm)
		worm.navigation.movement_enabled = not hold
		_watch(e, worm)
	swarm.swarm_searching.connect(func(_p: Vector3) -> void: e.searches[0] += 1)
	swarm.wander_moved.connect(func(_p: Vector3) -> void: e.moves[0] += 1)
	await _frames(3)
	return e


func _release(e: Dictionary) -> void:
	for w in e.worms:
		if is_instance_valid(w):
			w.navigation.movement_enabled = true


func _watch(e: Dictionary, worm: CharacterBody3D) -> void:
	e.worms.append(worm)
	e.states[worm] = []
	e.raised[worm] = [0]
	worm.state_machine.state_changed.connect(func(_from: StringName, to: StringName) -> void: e.states[worm].append(to))
	worm.alarm.alarm_raised.connect(func(_p: Vector3, _n: int) -> void: e.raised[worm][0] += 1)


func _free_swarm(e: Dictionary) -> void:
	if is_instance_valid(e.swarm):
		e.swarm.free()


func _state(worm: Node) -> StringName:
	return worm.state_machine.get_current_name()


func _all_in(e: Dictionary, names: Array) -> bool:
	for w in e.worms:
		if is_instance_valid(w) and not names.has(_state(w)):
			return false
	return true


func _make_bug(pos: Vector3, yaw: float) -> CharacterBody3D:
	var bug: CharacterBody3D = bug_scene.instantiate()
	root.add_child(bug)
	bug.global_position = pos
	bug.rotation.y = yaw
	return bug


func _frames_until(done: Callable, max_frames: int) -> int:
	for i in max_frames:
		if done.call():
			return i
		await physics_frame
	return max_frames


func _frames(count: int) -> void:
	for i in count:
		await physics_frame


## Physics frames for a number of game seconds at the current time scale.
func _frames_for(seconds: float) -> int:
	return ceili(seconds * Engine.physics_ticks_per_second / Engine.time_scale)


func _seconds(frames: int) -> float:
	return frames * Engine.time_scale / Engine.physics_ticks_per_second


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Three Worms, nobody in sight: they wander around home together and keep moving.
func _test_wander() -> void:
	Engine.time_scale = FAST
	var home := Vector3(-4, 0, 4)
	var e := await _make_swarm(home, [0.0, 0.0, 0.0])
	var last: Array = e.worms.map(func(w: Node3D) -> Vector3: return w.global_position)
	var walked: Array = [0.0, 0.0, 0.0]
	var farthest := [0.0]
	var spread := [0.0]
	await _frames_until(func() -> bool:
		for i in e.worms.size():
			var w: Node3D = e.worms[i]
			walked[i] += _flat(w.global_position, last[i])
			last[i] = w.global_position
			farthest[0] = maxf(farthest[0], _flat(w.global_position, home))
		spread[0] = maxf(spread[0], _flat(e.worms[0].global_position, e.worms[1].global_position))
		return false, _frames_for(24.0))
	var least: float = walked.min()
	_check("still wandering after 24 s", _all_in(e, [&"Wander"]))
	_check("picked new wander points (%d)" % e.moves[0], e.moves[0] >= 2)
	_check("every Worm keeps walking (least %.1f m in 24 s)" % least, least > 3.0)
	_check("stays near home (farthest %.1f m, radius 8)" % farthest[0], farthest[0] <= e.swarm.wander_radius + 2.0)
	_check("stays together (two Worms at most %.1f m apart)" % spread[0], spread[0] <= 6.0)
	_free_swarm(e)


## Worm1 sees the player: Alerted, alarm, the others close in, places in the ring, one bite at a
## time, a Worm with low HP runs home and heals once, then the player leaves and the swarm searches.
func _test_fight_retreat_and_lose() -> void:
	Engine.time_scale = FAST
	var home := Vector3(0, 0, -2)
	# Worm1 looks at the player (-Z), the other two look away.
	var e := await _make_swarm(home, [0.0, PI, PI], true)
	var seen: Vector3 = e.worms[0].global_position + Vector3(0, 0, -2.5)
	player.global_position = seen
	# Whoever turns to the player first notices it (they start walking at once).
	var alerted := func() -> Array: return e.worms.filter(func(w: Node) -> bool: return e.states[w].has(&"Alerted"))
	var used := await _frames_until(func() -> bool: return not alerted.call().is_empty(), 30)
	await _frames(2)
	var spotters: Array = alerted.call()
	_release(e)
	_check("one Worm sees the player: Alerted after %.1f s (%d Alerted)" % [_seconds(used), spotters.size()], spotters.size() == 1)
	var others: Array = e.worms.filter(func(w: Node) -> bool: return not spotters.has(w))
	_check("it raised one alarm, the others none", spotters.size() == 1 and e.raised[spotters[0]][0] == 1 and others.all(func(w: Node) -> bool: return e.raised[w][0] == 0))
	_check("the others close in at once (Surround), without Alerted", others.size() == 2 and others.all(func(w: Node) -> bool: return e.states[w].has(&"Surround")))
	_check("the swarm is fighting", e.swarm.is_fighting)
	await _frames(_frames_for(3.0))
	var ring: Node = e.swarm.ring
	var places: Array = e.worms.map(func(w: Node) -> Vector3: return ring.slot_for(w))
	var min_gap := INF
	for i in places.size():
		for j in range(i + 1, places.size()):
			min_gap = minf(min_gap, _flat(places[i], places[j]))
	var off_ring := 0.0
	for p in places:
		off_ring = maxf(off_ring, absf(_flat(p, player.global_position) - e.swarm.surround_radius))
	_check("three different places (closest two %.1f m apart)" % min_gap, min_gap > 2.5)
	_check("places on the 2.5 m ring (off by %.2f m at most)" % off_ring, off_ring < 0.6)

	Engine.time_scale = 1.0
	var hp_before: int = player_health.current_hp
	var most := [0]
	var biters := {}
	var bites := [0]
	for w in e.worms:
		w.state_machine.state_changed.connect(func(_f: StringName, to: StringName) -> void:
			if to == &"Attack":
				bites[0] += 1
				biters[w] = true)
	await _frames_until(func() -> bool:
		most[0] = maxi(most[0], ring.attackers())
		return false, _frames_for(8.0))
	_check("never more than one biting at a time (most %d)" % most[0], most[0] == 1)
	_check("takes turns: %d bites by %d Worms in 8 s" % [bites[0], biters.size()], bites[0] >= 3 and biters.size() >= 2)
	_check("the bites hurt (player HP %d -> %d)" % [hp_before, player_health.current_hp], player_health.current_hp < hp_before and _sum_of(hp_before - player_health.current_hp, 8, 14))

	Engine.time_scale = FAST
	var w2: Node3D = e.worms[1]
	w2.health.take_damage(15)
	# Up to a whole heavy leap (dash + 1 s) may finish first: armor keeps it biting (x, 18 Dec).
	used = await _frames_until(func() -> bool: return _state(w2) == &"Retreat", _frames_for(2.5))
	_check("Worm2 at 5/20 HP: Retreat", _state(w2) == &"Retreat")
	used = await _frames_until(func() -> bool: return _flat(w2.global_position, home) < 1.5, _frames_for(6.0))
	_check("runs home (%.1f s)" % _seconds(used), _flat(w2.global_position, home) < 1.5)
	used = await _frames_until(func() -> bool: return _state(w2) != &"Retreat", _frames_for(6.0))
	_check("rests and heals (HP %d)" % w2.health.current_hp, w2.health.current_hp >= 11)
	_check("then back to the fight (%s)" % _state(w2), [&"Surround", &"Attack"].has(_state(w2)))
	w2.health.take_damage(w2.health.current_hp - 4)
	await _frames(_frames_for(1.0))
	_check("runs only once: low again, but no Retreat", _state(w2) != &"Retreat" and e.states[w2].count(&"Retreat") == 1)

	var searches: int = e.searches[0]
	player.global_position = park
	used = await _frames_until(func() -> bool: return e.swarm.is_searching, _frames_for(4.0))
	_check("player gone: the swarm searches after %.1f s" % _seconds(used), e.swarm.is_searching and e.searches[0] > searches)
	await _frames(5)
	_check("everyone wanders to the spot", _all_in(e, [&"Wander"]))
	used = await _frames_until(func() -> bool:
		for w in e.worms:
			if _flat(w.global_position, seen) > 2.5:
				return false
		return true, _frames_for(5.0))
	_check("all reach the last seen spot (%.1f s)" % _seconds(used), _seconds(used) < 5.0)
	var moves: int = e.moves[0]
	used = await _frames_until(func() -> bool: return not e.swarm.is_searching, _frames_for(6.0))
	_check("looks around for about 3 s, then wanders again (%.1f s)" % _seconds(used), not e.swarm.is_searching and e.moves[0] > moves and _seconds(used) >= 2.5)
	_free_swarm(e)


## A Worm that notices the player warns a Bug; a Bug that notices it sends the swarm searching.
func _test_alarms() -> void:
	Engine.time_scale = FAST
	var e := await _make_swarm(Vector3(-3, 0, -2), [0.0], true)
	var bug := _make_bug(Vector3(3, 0, -2), -PI / 2.0)  # looking +X, away from the player
	var bug_states: Array = []
	bug.state_machine.state_changed.connect(func(_f: StringName, to: StringName) -> void: bug_states.append(to))
	# The Bug's state machine starts a frame later; an alarm before that has no one listening.
	await _frames(3)
	player.global_position = e.worms[0].global_position + Vector3(0, 0, -2.5)
	await _frames_until(func() -> bool: return bug_states.has(&"Investigate"), 30)
	_check("Worm's alarm reaches the Bug: Investigate", bug_states.has(&"Investigate"))
	_check("the Bug had not seen the player itself", not bug.perception.is_alerted)
	_free_swarm(e)
	bug.free()
	player.global_position = park
	await _frames(5)

	bug = _make_bug(Vector3(0, 0, 0), 0.0)  # looking -Z, at the player
	e = await _make_swarm(Vector3(0, 0, 6), [PI, PI, PI], true)  # looking +Z, away
	player.global_position = Vector3(0, 0, -2.5)
	await _frames_until(func() -> bool: return e.searches[0] > 0, 30)
	_release(e)
	await _frames(2)
	_check("Bug's alarm reaches the swarm: it searches the spot", e.searches[0] == 1 and e.swarm.is_searching)
	_check("every Worm heads there (Wander, running)", _all_in(e, [&"Wander"]))
	_free_swarm(e)
	bug.free()
	player.global_position = park
	await _frames(5)


## The player stands past the closed Core gate, seen but not reachable: the swarm does not close
## in on nothing, keeps wandering (never frozen) and attacks once the gate opens.
func _test_unreachable() -> void:
	Engine.time_scale = FAST
	player.global_position = Vector3(0, 0, 20)
	var e := await _make_swarm(Vector3(0, 0, 12), [PI, PI, PI], true)  # looking +Z, at the gate, 8 m
	var noticed := func() -> bool: return e.worms.any(func(w: Node) -> bool: return w.perception.is_alerted)
	var used := await _frames_until(noticed, _frames_for(2.0))
	_check("notices the player past the gate (%.1f s)" % _seconds(used), noticed.call())
	await _frames(5)
	_release(e)
	_check("but no way there: the swarm does not close in", not e.swarm.is_fighting and _all_in(e, [&"Wander"]))
	var last: Array = e.worms.map(func(w: Node3D) -> Vector3: return w.global_position)
	var fights := [0]
	e.swarm.swarm_alerted.connect(func(_p: Vector3) -> void: fights[0] += 1)
	var walked: Array = [0.0, 0.0, 0.0]
	await _frames_until(func() -> bool:
		for i in e.worms.size():
			walked[i] += _flat(e.worms[i].global_position, last[i])
			last[i] = e.worms[i].global_position
		return false, _frames_for(8.0))
	_check("never frozen: every Worm keeps moving (least %.1f m in 8 s)" % walked.min(), walked.min() > 2.0)
	_check("and does not close in on nothing again (%d new fights)" % fights[0], fights[0] == 0)
	nav.set_door_open(&"HubCoreGate", true)
	# Wandering, they may face away: the player makes itself heard so they come and look.
	await _frames(_frames_for(0.5))
	events.noise_emitted.emit(player.global_position, 20.0, player)
	used = await _frames_until(func() -> bool: return e.swarm.is_fighting and not _all_in(e, [&"Wander"]), _frames_for(10.0))
	_check("gate opens: closes in again within %.1f s" % _seconds(used), e.swarm.is_fighting and _seconds(used) < 10.0)
	_free_swarm(e)
	nav.set_door_open(&"HubCoreGate", false)
	await _settle()
	player.global_position = park


## A hit from behind while nobody sees the player: Hit, then Alerted toward the hit; with
## nobody noticing anyone the swarm gives up after blind_time and searches.
func _test_hit_from_out_of_sight() -> void:
	Engine.time_scale = 1.0
	var e := await _make_swarm(Vector3(-4, 0, 4), [0.0, 0.0, 0.0])
	var w1: Node3D = e.worms[0]
	var hitbox: Area3D = _make_hitbox(5)
	hitbox.global_position = w1.global_position + w1.global_basis.z * 0.6 + Vector3.UP * 0.3
	await _swing(hitbox)
	_check("hit: HP 20 -> %d" % w1.health.current_hp, w1.health.current_hp == 15)
	await _frames(30)
	_check("Hit, then Alerted toward the hit", e.states[w1].has(&"Hit") and e.states[w1].has(&"Alerted"))
	_check("the swarm fights", e.swarm.is_fighting)
	Engine.time_scale = FAST
	var used := await _frames_until(func() -> bool: return e.swarm.is_searching, _frames_for(5.0))
	_check("nobody sees anyone: searches after %.1f s (blind_time 2 s)" % _seconds(used), e.swarm.is_searching)
	hitbox.free()
	_free_swarm(e)


## A Worm killed in a fight leaves the swarm; the others share the ring.
func _test_death() -> void:
	Engine.time_scale = FAST
	var e := await _make_swarm(Vector3(0, 0, -2), [0.0, PI, PI], true)
	player.global_position = e.worms[0].global_position + Vector3(0, 0, -2.5)
	await _frames_until(func() -> bool: return e.swarm.is_fighting, 30)
	_release(e)
	await _frames(_frames_for(1.5))
	var kills: Array = []
	var on_kill := func(id: StringName, xp: int, _p: Vector3) -> void: kills.append([id, xp])
	events.enemy_killed.connect(on_kill)
	var w2: Node3D = e.worms[1]
	w2.health.take_damage(100)
	await _frames(2)
	_check("killed: Dead", _state(w2) == &"Dead")
	_check("left the swarm (%d members) and the ring" % e.swarm.members.size(), e.swarm.members.size() == 2 and not e.swarm.ring.worms().has(w2))
	_check("enemy_killed once: %s" % str(kills), kills.size() == 1 and kills[0][0] == &"worm" and kills[0][1] == 6)
	await _frames(_frames_for(1.0))
	var a: Vector3 = e.swarm.ring.slot_for(e.worms[0])
	var b: Vector3 = e.swarm.ring.slot_for(e.worms[2])
	_check("the other two share the ring (%.1f m apart)" % _flat(a, b), _flat(a, b) > 3.5)
	_check("the dead Worm left the scene", not is_instance_valid(w2))
	events.enemy_killed.disconnect(on_kill)
	_free_swarm(e)
	player.global_position = park


## Takedown (4.14) on a Worm in a fighting swarm: wired like the Bug but opens under 40 %, the
## finish kills it the usual way (died -> Dead -> swarm.leave), its place in the ring is shared
## out again, bites still go one at a time and it leaves the scene.
func _test_takedown() -> void:
	Engine.time_scale = FAST
	var e := await _make_swarm(Vector3(0, 0, -2), [0.0, PI, PI], true, true)
	player.global_position = e.worms[0].global_position + Vector3(0, 0, -2.5)
	await _frames_until(func() -> bool: return e.swarm.is_fighting, 30)
	_release(e)
	await _frames(_frames_for(1.5))
	Engine.time_scale = 1.0
	var w2: CharacterBody3D = e.worms[1]
	var target: Node3D = w2.get_node("TakedownTarget")
	var frozen: Array[Node] = [w2.state_machine, w2.navigation, w2.get_node("EnemyAnimator"), w2.perception]
	_check("Worm TakedownTarget wired: HP, model, 4 AI nodes, 40 %",
		target.health == w2.health and target.visual == w2.model and target.freeze_nodes == frozen
		and is_equal_approx(target.threshold, 0.4))
	_check("Worm2 has a place in the ring", e.swarm.ring.worms().has(w2))
	var kills: Array = []
	var on_kill := func(id: StringName, _xp: int, _p: Vector3) -> void: kills.append(id)
	events.enemy_killed.connect(on_kill)

	w2.health.take_damage(12)  # 20 -> 8 HP (40 %)
	_check("8/20 HP: window open, AI frozen", target.is_open()
		and frozen.all(func(n: Node) -> bool: return n.process_mode == Node.PROCESS_MODE_DISABLED))
	_check("begin() locks it", target.begin())
	target.finish(1.0, w2.global_position + Vector3(0, 0, -1))
	await _frames(2)
	_check("takedown kill: Dead, model hidden", _state(w2) == &"Dead" and not w2.model.visible)
	_check("left the swarm (%d members) and the ring" % e.swarm.members.size(),
		e.swarm.members.size() == 2 and not e.swarm.ring.worms().has(w2))
	_check("enemy_killed once: %s" % str(kills), kills == [&"worm"])
	await _frames(_frames_for(1.0))
	var a: Vector3 = e.swarm.ring.slot_for(e.worms[0])
	var b: Vector3 = e.swarm.ring.slot_for(e.worms[2])
	_check("the other two share the ring (%.1f m apart)" % _flat(a, b), _flat(a, b) > 3.5)
	_check("still one bite at a time (%d)" % e.swarm.ring.attackers(), e.swarm.ring.attackers() <= 1)
	_check("the Worm left the scene", not is_instance_valid(w2))
	events.enemy_killed.disconnect(on_kill)
	_free_swarm(e)
	player.global_position = park


## A Worm with no swarm above it makes a swarm of its own and works the same.
func _test_lone_worm() -> void:
	Engine.time_scale = FAST
	var worm: CharacterBody3D = worm_scene.instantiate()
	root.add_child(worm)
	worm.global_position = Vector3(-4, 0, 4)
	var states: Array = []
	worm.state_machine.state_changed.connect(func(_f: StringName, to: StringName) -> void: states.append(to))
	await _frames(3)
	_check("lone Worm: a swarm of its own", worm.swarm != null and worm.swarm.members == [worm])
	var last := [worm.global_position]
	var walked := [0.0]
	await _frames_until(func() -> bool:
		walked[0] += _flat(worm.global_position, last[0])
		last[0] = worm.global_position
		return false, _frames_for(8.0))
	_check("wanders (%.1f m in 8 s)" % walked[0], walked[0] > 2.0)
	player.global_position = worm.global_position - worm.global_basis.z * 2.5
	Engine.time_scale = 1.0
	await _frames_until(func() -> bool: return states.has(&"Attack"), _frames_for(6.0))
	_check("and fights: Alerted, Surround, Attack", states.has(&"Alerted") and states.has(&"Surround") and states.has(&"Attack"))
	worm.free()
	player.global_position = park


func _make_hitbox(damage: int) -> Area3D:
	var hitbox: Area3D = hitbox_script.new()
	hitbox.collision_layer = 16
	hitbox.collision_mask = 0
	hitbox.damage = damage
	hitbox.knockback = 3.0
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.4
	shape.shape = sphere
	hitbox.add_child(shape)
	root.add_child(hitbox)
	return hitbox


## One player swing: the hitbox is on for a few frames, then off again.
func _swing(hitbox: Area3D) -> void:
	hitbox.set_active(true)
	await _frames(4)
	hitbox.set_active(false)
	await _frames(4)


## Waits until the navigation map has taken the latest changes (same as test_bug.gd).
func _settle() -> void:
	var it := NavigationServer3D.map_get_iteration_id(map)
	var frames := 0
	while NavigationServer3D.map_get_iteration_id(map) == it and frames < 600:
		await physics_frame
		frames += 1
	for i in 30:
		await physics_frame


## True if `total` is a sum of light bites (`light`) and heavy attacks (`heavy`), x 18 Dec 2026.
func _sum_of(total: int, light: int, heavy: int) -> bool:
	for n in range(total / heavy + 1):
		if (total - n * heavy) % light == 0:
			return true
	return false
