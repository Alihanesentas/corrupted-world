extends SceneTree
## Headless test for the Bug (5.4) on the real map with a stand-in player (body, Hurtbox,
## HealthComponent): patrol, a sound, sight and chase, the bite, losing the player, no path
## and a blocked corridor, a seen but unreachable player and the path opening, being hit and
## killed, a takedown (4.14) and its missed window, and walking up and down two ramps. Each part stays well under 60 s.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_bug.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

## Loaded at run time, not preloaded: the world holds Interactables, whose script needs
## the Events autoload (architecture.md, tests).
const WORLD_PATH := "res://world/world.tscn"
const NAV := preload("res://world/navigation/world_navigation.tscn")
## Every _check below; fewer means a script error skipped some.
const EXPECTED_CHECKS := 45
## Walking parts run four times faster than real time. Bites and hits run at 1: their
## hitbox is open for 0.15 s, which would be only one or two physics frames at 4x.
const FAST := 4.0

## Loaded at run time: compiling them with this script would happen before the Events
## autoload exists (same as test_perception.gd).
var bug_scene: PackedScene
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
## Out of sight of the hub (Memory region), where the player waits when not needed.
var park: Vector3


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	events = get_root().get_node("Events")
	bug_scene = load("res://enemies/bug/bug.tscn")
	hurtbox_script = load("res://components/hurtbox.gd")
	health_script = load("res://components/health_component.gd")
	hitbox_script = load("res://components/hitbox.gd")
	world = (load(WORLD_PATH) as PackedScene).instantiate() as Node3D
	root.add_child(world)
	nav = NAV.instantiate() as Node3D
	root.add_child(nav)
	map = (nav.get_node("Main") as NavigationRegion3D).get_navigation_map()
	park = _pos("Navigation/Memory")
	_make_player()
	await _settle()

	await _test_patrol_sound_chase_bite_lost()
	await _test_no_path_and_stuck()
	await _test_unreachable_then_open()
	await _test_hit_and_death()
	await _test_takedown()
	await _test_ramps()

	Engine.time_scale = 1.0
	_check("all %d checks ran (got %d)" % [EXPECTED_CHECKS, checks], checks == EXPECTED_CHECKS)
	print("RESULT: ", "OK" if failures == 0 else "%d FAILED" % failures)
	quit(1 if failures > 0 else 0)


func _check(label: String, ok: bool) -> void:
	checks += 1
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failures += 1


## A stand-in for the player: in the "player" group (Perception finds it), can be bitten.
## It does not move by itself and makes no sound.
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
	player.global_position = park


## A Bug at pos looking along yaw, walking the given points. Returned dictionary: bug,
## states (names in order), stuck and no_path counts, markers (freed with the bug).
## takedown false: its TakedownTarget never opens (threshold 0), so the other parts keep
## their own HP steps and game speed; only _test_takedown turns it on.
func _make_bug(pos: Vector3, points: Array[Vector3], yaw: float = 0.0, takedown: bool = false) -> Dictionary:
	var bug: CharacterBody3D = bug_scene.instantiate()
	if not takedown:
		bug.get_node("TakedownTarget").threshold = 0.0
	var markers: Array[Node3D] = []
	for p in points:
		var m := Marker3D.new()
		root.add_child(m)
		m.global_position = p
		markers.append(m)
		bug.patrol_points.append(m)
	root.add_child(bug)
	bug.global_position = pos
	bug.rotation.y = yaw
	var e := {"bug": bug, "states": [], "stuck": 0, "no_path": 0, "markers": markers}
	bug.state_machine.state_changed.connect(func(_from: StringName, to: StringName) -> void: e.states.append(to))
	bug.navigation.stuck.connect(func() -> void: e.stuck += 1)
	bug.navigation.path_not_found.connect(func() -> void: e.no_path += 1)
	await _frames(5)
	return e


func _free_bug(e: Dictionary) -> void:
	if is_instance_valid(e.bug):
		e.bug.free()
	for m in e.markers:
		m.free()


func _state(e: Dictionary) -> StringName:
	return e.bug.state_machine.get_current_name()


## True if names appear in this order (not necessarily next to each other) from index from.
func _went_through(e: Dictionary, names: Array, from: int = 0) -> bool:
	var i := 0
	for k in range(from, e.states.size()):
		if i < names.size() and e.states[k] == names[i]:
			i += 1
	return i == names.size()


## Runs physics frames until done returns true or max_frames pass. Returns the frames used.
func _frames_until(done: Callable, max_frames: int) -> int:
	for i in max_frames:
		if done.call():
			return i
		await physics_frame
	return max_frames


func _frames(count: int) -> void:
	for i in count:
		await physics_frame


## Game seconds for a number of physics frames at the current time scale.
func _seconds(frames: int) -> float:
	return frames * Engine.time_scale / Engine.physics_ticks_per_second


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## One Bug through a whole encounter in the hub: patrol, a sound, the player seen, bites,
## the player gone.
func _test_patrol_sound_chase_bite_lost() -> void:
	Engine.time_scale = FAST
	var a := Vector3(-6, 0, -6)
	var b := Vector3(6, 0, -6)
	var e := await _make_bug(Vector3(0, 0, -6), [a, b])
	var bug: CharacterBody3D = e.bug

	# Patrol: A, then B, then A again.
	var near := [INF, INF]
	var turns := [0]
	var last_index := [bug.patrol_index]
	var used := await _frames_until(func() -> bool:
		near[0] = minf(near[0], _flat(bug.global_position, a))
		near[1] = minf(near[1], _flat(bug.global_position, b))
		if bug.patrol_index != last_index[0]:
			turns[0] += 1
			last_index[0] = bug.patrol_index
		return turns[0] >= 3, 900)
	_check("patrol: A, B, A in %.1f s" % _seconds(used), turns[0] >= 3)
	_check("reaches both points (A %.2f m, B %.2f m)" % [near[0], near[1]], near[0] < 0.9 and near[1] < 0.9)
	_check("only Patrol while nothing happens", e.states.all(func(s: StringName) -> bool: return s == &"Patrol"))

	# A sound 8 m away: go there, look around, back to the route.
	var spot := bug.global_position + Vector3(0, 0, 8)
	var before: int = e.states.size()
	events.noise_emitted.emit(spot, 12.0, null)
	await _frames(2)
	_check("sound: Investigate at once", _state(e) == &"Investigate")
	var closest := [INF]
	used = await _frames_until(func() -> bool:
		closest[0] = minf(closest[0], _flat(bug.global_position, spot))
		return _state(e) == &"Patrol", 600)
	_check("walks to the sound (%.2f m off)" % closest[0], closest[0] < 1.0)
	_check("then Return and Patrol after %.1f s (3 s look included)" % _seconds(used),
		_went_through(e, [&"Investigate", &"Return", &"Patrol"], before) and _seconds(used) > 4.0 and _seconds(used) < 20.0)

	# The player steps in front of it: Chase.
	player.global_position = bug.global_position - bug.global_basis.z * 6.0
	used = await _frames_until(func() -> bool: return _state(e) == &"Chase", 120)
	_check("player 6 m ahead: Chase after %.1f s" % _seconds(used), _state(e) == &"Chase" and _seconds(used) < 2.0)

	# Bites at real speed: 14 damage each, every third a 25 damage lunge (x, 18 Dec 2026),
	# at least the cooldown apart.
	Engine.time_scale = 1.0
	var hp_before: int = player_health.current_hp
	var bite_times: Array[float] = []
	var frame := [0]
	e.bug.state_machine.state_changed.connect(func(_f: StringName, to: StringName) -> void:
		if to == &"Attack":
			bite_times.append(_seconds(frame[0])))
	await _frames_until(func() -> bool:
		frame[0] += 1
		return bite_times.size() >= 3, 600)
	await _frames(40)
	var lost: int = hp_before - player_health.current_hp
	_check("bites: 3 Attacks, player lost %d HP" % lost, bite_times.size() >= 3 and lost >= 28 and _sum_of(lost, 14, 25))
	var gap := bite_times[2] - bite_times[1] if bite_times.size() >= 3 else 0.0
	_check("bites %.2f s apart (cooldown 0.9 s)" % gap, gap >= 0.85 and gap < 2.0)

	# The player vanishes behind walls: search the last seen spot, then back to the route.
	Engine.time_scale = FAST
	before = e.states.size()
	player.global_position = park
	used = await _frames_until(func() -> bool: return _went_through(e, [&"Investigate", &"Return", &"Patrol"], before), 900)
	_check("player gone: Investigate, Return, Patrol in %.1f s" % _seconds(used), _went_through(e, [&"Investigate", &"Return", &"Patrol"], before))
	_check("never stuck in the hub", e.stuck == 0)
	_free_bug(e)


## A sound it cannot reach and a corridor blocked by a wall the walk map does not know:
## the Bug must keep going, never stand frozen.
func _test_no_path_and_stuck() -> void:
	Engine.time_scale = FAST
	var e := await _make_bug(Vector3(-6, 0, 6), [Vector3(-6, 0, 6), Vector3(6, 0, 6)])
	var bug: CharacterBody3D = e.bug
	await _frames(30)
	# Behind the closed Core gate (open in the greybox, closed on the walk map).
	var before: int = e.states.size()
	events.noise_emitted.emit(Vector3(0, 0, 24), 60.0, null)
	var used := await _frames_until(func() -> bool: return _went_through(e, [&"Investigate", &"Return", &"Patrol"], before), 120)
	_check("sound behind a closed gate: Investigate, Return, Patrol in %.1f s" % _seconds(used), _went_through(e, [&"Investigate", &"Return", &"Patrol"], before))
	_check("because no path was found", e.no_path >= 1)
	var from := bug.global_position
	await _frames(60)
	_check("and it walks on (%.1f m)" % _flat(bug.global_position, from), _flat(bug.global_position, from) > 1.0)
	_free_bug(e)

	# A wall across the north corridor, between the two patrol points.
	var wall := StaticBody3D.new()
	wall.collision_layer = 1
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(8.0, 3.0, 0.5)
	shape.shape = box
	wall.add_child(shape)
	root.add_child(wall)
	wall.global_position = Vector3(0.0, 1.5, -25.0)
	var near := Vector3(0, 0, -21)
	e = await _make_bug(near, [near, Vector3(0, 0, -29)])
	bug = e.bug
	used = await _frames_until(func() -> bool: return e.stuck > 0, 300)
	_check("blocked corridor: stuck after %.1f s" % _seconds(used), e.stuck >= 1)
	var back := await _frames_until(func() -> bool: return _flat(bug.global_position, near) < 1.0, 240)
	_check("goes on to the next point (back at the start after %.1f s)" % _seconds(back), _flat(bug.global_position, near) < 1.0)
	_check("still patrolling", _state(e) == &"Patrol")
	_free_bug(e)
	wall.free()


## The player stands where it can be seen but not reached (past the closed Core gate).
## The Bug gives up the chase, checks every 2 s, and chases again once the gate opens.
func _test_unreachable_then_open() -> void:
	Engine.time_scale = FAST
	player.global_position = Vector3(0, 0, 20)
	var e := await _make_bug(Vector3(0, 0, 9), [], PI)  # looking +Z, at the gate
	var used := await _frames_until(func() -> bool: return e.states.has(&"Chase"), 120)
	_check("sees the player past the gate: Chase after %.1f s" % _seconds(used), e.states.has(&"Chase"))
	await _frames_until(func() -> bool: return _state(e) == &"Patrol", 120)
	_check("no path: back to Patrol", _state(e) == &"Patrol" and e.no_path >= 1)
	var chases: int = e.states.count(&"Chase")
	await _frames(int(6.0 * Engine.physics_ticks_per_second / Engine.time_scale))
	var extra: int = e.states.count(&"Chase") - chases
	_check("checks only every 2 s: %d Chase tries in 6 s (no flipping)" % extra, extra <= 3)
	_check("keeps watching the player meanwhile", e.bug.perception.can_see_target)
	# Not _settle here: the 2 s check may come while the map is still taking the change.
	var before: int = e.states.size()
	nav.set_door_open(&"HubCoreGate", true)
	used = await _frames_until(func() -> bool: return e.states.size() > before and e.states.slice(before).has(&"Chase"), 120)
	_check("gate opens: Chase again within %.1f s" % _seconds(used), e.states.slice(before).has(&"Chase") and _seconds(used) <= 2.5)
	await _frames_until(func() -> bool: return e.bug.global_position.z > 14.0, 240)
	_check("and walks through the gate (z %.1f)" % e.bug.global_position.z, e.bug.global_position.z > 14.0)
	_free_bug(e)
	nav.set_door_open(&"HubCoreGate", false)
	await _settle()
	player.global_position = park


## A player hitbox hits it from behind: damage, a push, the search toward the hit; hit
## until dead: enemy_killed once and the Bug leaves the scene.
func _test_hit_and_death() -> void:
	Engine.time_scale = 1.0
	var e := await _make_bug(Vector3(0, 0, 0), [])
	var bug: CharacterBody3D = e.bug
	var kills: Array = []
	var on_kill := func(id: StringName, xp: int, _p: Vector3) -> void: kills.append([id, xp])
	events.enemy_killed.connect(on_kill)
	var hitbox: Area3D = hitbox_script.new()
	hitbox.collision_layer = 16
	hitbox.collision_mask = 0
	hitbox.damage = 12
	hitbox.knockback = 4.0
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.5
	shape.shape = sphere
	hitbox.add_child(shape)
	root.add_child(hitbox)

	var from := bug.global_position
	hitbox.global_position = bug.global_position + bug.global_basis.z * 0.8 + Vector3.UP * 0.5
	await _swing(hitbox)
	_check("hit: HP 50 -> %d" % bug.health.current_hp, bug.health.current_hp == 38)
	_check("Hit state", e.states.has(&"Hit"))
	await _frames(20)
	_check("pushed away from the hit (%.2f m)" % _flat(bug.global_position, from), _flat(bug.global_position, from) > 0.3 and bug.global_position.z < from.z)
	await _frames(30)
	_check("had not noticed anyone: searches where the hit came from", _state(e) == &"Investigate")

	for i in 6:
		if not is_instance_valid(bug) or bug.health.is_dead():
			break
		hitbox.global_position = bug.global_position + Vector3.UP * 0.5
		await _swing(hitbox)
	_check("dead after 5 hits", is_instance_valid(bug) and bug.health.is_dead() and _state(e) == &"Dead")
	_check("enemy_killed once: %s" % str(kills), kills.size() == 1 and kills[0][0] == &"bug" and kills[0][1] == 10)
	await _frames(ceili((bug.remove_delay + 0.2) * Engine.physics_ticks_per_second / Engine.time_scale))
	_check("the Bug left the scene", not is_instance_valid(bug))
	events.enemy_killed.disconnect(on_kill)
	hitbox.free()
	_free_bug(e)


## Takedown (4.14): the TakedownTarget is wired to this Bug, a hit under 25 % freezes it,
## the finish kills it the usual way (died -> Dead -> enemy_killed) and it leaves the scene.
## A missed window lets the AI run again and does not come back this life.
func _test_takedown() -> void:
	Engine.time_scale = 1.0
	var e := await _make_bug(Vector3(0, 0, 0), [], 0.0, true)
	var bug: CharacterBody3D = e.bug
	var target: Node3D = bug.get_node("TakedownTarget")
	var frozen := _ai_nodes(bug)
	_check("TakedownTarget wired: HP, model, 4 AI nodes, 25 %",
		target.health == bug.health and target.visual == bug.model and target.freeze_nodes == frozen
		and is_equal_approx(target.threshold, 0.25))
	var died := [0]
	bug.health.died.connect(func() -> void: died[0] += 1)
	var kills: Array = []
	var on_kill := func(id: StringName, _xp: int, _p: Vector3) -> void: kills.append(id)
	events.enemy_killed.connect(on_kill)

	bug.health.take_damage(40)  # 50 -> 10 HP (20 %)
	_check("10/50 HP: takedown window open", target.is_open())
	_check("AI, walking, animation and senses frozen",
		frozen.all(func(n: Node) -> bool: return n.process_mode == Node.PROCESS_MODE_DISABLED))
	var at := bug.global_position
	await _frames(20)
	_check("stands still while staggered (%.2f m)" % _flat(bug.global_position, at), _flat(bug.global_position, at) < 0.05)
	_check("begin() locks it", target.begin())
	target.finish(1.0, bug.global_position + Vector3(0, 0, -1))
	await _frames(2)
	_check("finish: died once, Dead, model hidden", died[0] == 1 and _state(e) == &"Dead" and not bug.model.visible)
	_check("enemy_killed once: %s" % str(kills), kills == [&"bug"])
	_check("game speed back to normal (%.2f)" % Engine.time_scale, is_equal_approx(Engine.time_scale, 1.0))
	await _frames(ceili((bug.remove_delay + 0.2) * Engine.physics_ticks_per_second))
	_check("the Bug left the scene", not is_instance_valid(bug))
	events.enemy_killed.disconnect(on_kill)
	_free_bug(e)

	e = await _make_bug(Vector3(0, 0, 0), [], 0.0, true)
	bug = e.bug
	target = bug.get_node("TakedownTarget")
	frozen = _ai_nodes(bug)
	bug.health.take_damage(40)
	var end := Time.get_ticks_msec() + int((target.window + 0.3) * 1000.0)
	while Time.get_ticks_msec() < end:
		await physics_frame
	_check("missed window: closed, AI nodes run again",
		not target.is_open() and frozen.all(func(n: Node) -> bool: return n.process_mode != Node.PROCESS_MODE_DISABLED))
	bug.health.take_damage(1)
	_check("no second window this life", not target.is_open() and bug.health.current_hp == 9)
	_free_bug(e)


## The nodes a takedown must stop, in the order bug.tscn lists them.
func _ai_nodes(bug: CharacterBody3D) -> Array[Node]:
	return [bug.state_machine, bug.navigation, bug.get_node("EnemyAnimator"), bug.perception]


## One player swing: the hitbox is on for a few frames, then off again.
func _swing(hitbox: Area3D) -> void:
	hitbox.set_active(true)
	await _frames(4)
	hitbox.set_active(false)
	await _frames(4)


## Patrols between the bottom and the top of two real ramps, three times each way.
func _test_ramps() -> void:
	Engine.time_scale = 2.0
	var ramps := {
		"Memory ramp": [Vector3(0, 0, -66.5), Vector3(0, 2, -73.5)],
		"Network north ramp": [Vector3(49.5, 0, -13), Vector3(58.5, 3, -13)],
	}
	for ramp_name: String in ramps:
		var bottom := NavigationServer3D.map_get_closest_point(map, ramps[ramp_name][0])
		var top := NavigationServer3D.map_get_closest_point(map, ramps[ramp_name][1])
		var e := await _make_bug(bottom, [bottom, top])
		var bug: CharacterBody3D = e.bug
		bug.perception.process_mode = Node.PROCESS_MODE_DISABLED
		var turns := [0]
		var last_index := [bug.patrol_index]
		var high := [0.0]
		var used := await _frames_until(func() -> bool:
			high[0] = maxf(high[0], bug.global_position.y)
			if bug.patrol_index != last_index[0]:
				turns[0] += 1
				last_index[0] = bug.patrol_index
			return turns[0] >= 7, 1800)
		_check("%s: 3 times up and down in %.1f s (top reached: %.1f m)" % [ramp_name, _seconds(used), high[0]],
			turns[0] >= 7 and high[0] > top.y - 0.3)
		_check("%s: never stuck, always a path" % ramp_name, e.stuck == 0 and e.no_path == 0)
		_free_bug(e)


func _pos(path: String) -> Vector3:
	return (world.get_node(path) as Node3D).global_position


## Waits until the navigation map has taken the latest changes (same as test_navigation.gd).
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
