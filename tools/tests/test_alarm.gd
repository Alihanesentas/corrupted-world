extends SceneTree
## Headless test for the alarm (5.3) on the real map. Bare EnemyAlarm nodes high above the map
## check reach, walls, cooldowns and switching off; real Bugs check what happens with an alarm:
## a Bug that starts a chase warns a calm one, which runs to the spot without passing the alarm
## on, then raises its own once it sees the player; a chasing Bug ignores alarms; an alarm to a
## spot it cannot reach ends in Return and Patrol (never frozen); a dead Bug neither raises nor
## receives. Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_alarm.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

## Loaded at run time, not preloaded: the world holds Interactables, whose script needs
## the Events autoload (architecture.md, tests).
const WORLD_PATH := "res://world/world.tscn"
const NAV := preload("res://world/navigation/world_navigation.tscn")
## Every _check below; fewer means a script error skipped some.
const EXPECTED_CHECKS := 27
const FAST := 4.0
## Height for the bare alarms: above every wall and roof of the map.
const SKY := 50.0

## Loaded at run time: compiling them with this script would happen before the Events
## autoload exists (same as test_bug.gd).
var bug_scene: PackedScene
var alarm_script: Script

var failures := 0
var checks := 0
var world: Node3D
var nav: Node3D
var map: RID
var player: CharacterBody3D
var park: Vector3


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	bug_scene = load("res://enemies/bug/bug.tscn")
	alarm_script = load("res://ai/enemy_alarm.gd")
	world = (load(WORLD_PATH) as PackedScene).instantiate() as Node3D
	root.add_child(world)
	nav = NAV.instantiate() as Node3D
	root.add_child(nav)
	map = (nav.get_node("Main") as NavigationRegion3D).get_navigation_map()
	park = (world.get_node("Navigation/Memory") as Node3D).global_position
	_make_player()
	await _settle()

	await _test_reach_and_walls()
	await _test_cooldowns()
	await _test_bug_warns_bug()
	await _test_unreachable_spot()
	await _test_dead_bug()

	Engine.time_scale = 1.0
	_check("all %d checks ran (got %d)" % [EXPECTED_CHECKS, checks], checks == EXPECTED_CHECKS)
	print("RESULT: ", "OK" if failures == 0 else "%d FAILED" % failures)
	quit(1 if failures > 0 else 0)


func _check(label: String, ok: bool) -> void:
	checks += 1
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failures += 1


## A stand-in for the player: in the "player" group so Perception finds it. Never moves.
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
	root.add_child(player)
	player.global_position = park


## An EnemyAlarm on its own (no enemy), with the Bug's defaults (12 m, 0.5 through walls, 5 s).
func _make_alarm(pos: Vector3) -> Node3D:
	var alarm: Node3D = alarm_script.new()
	alarm.show_mark = false
	root.add_child(alarm)
	alarm.global_position = pos
	return alarm


## A wall (world layer) across the X axis at x, high in the sky next to the bare alarms.
func _make_wall(x: float) -> StaticBody3D:
	var wall := StaticBody3D.new()
	wall.collision_layer = 1
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.5, 6.0, 20.0)
	shape.shape = box
	wall.add_child(shape)
	root.add_child(wall)
	wall.global_position = Vector3(x, SKY, 0.0)
	return wall


## A Bug at pos looking along yaw, walking the given points. Returned dictionary: bug,
## states (names in order), raised_in (the state it was in at each alarm it raised),
## no_path count, markers.
func _make_bug(pos: Vector3, points: Array[Vector3], yaw: float = 0.0) -> Dictionary:
	var bug: CharacterBody3D = bug_scene.instantiate()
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
	var e := {"bug": bug, "states": [], "raised_in": [], "no_path": 0, "markers": markers}
	bug.state_machine.state_changed.connect(func(_from: StringName, to: StringName) -> void: e.states.append(to))
	bug.alarm.alarm_raised.connect(func(_p: Vector3, _n: int) -> void: e.raised_in.append(bug.state_machine.get_current_name()))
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


## Who hears an alarm: 12 m in the open, 6 m through a wall, never itself, never a switched-off one.
func _test_reach_and_walls() -> void:
	var raiser := _make_alarm(Vector3(0, SKY, 0))
	var near := _make_alarm(Vector3(11, SKY, 0))
	var far := _make_alarm(Vector3(-13, SKY, 0))
	var heard: Array[Node3D] = []
	for a in [raiser, near, far]:
		a.alarm_received.connect(func(_p: Vector3, _f: Node3D) -> void: heard.append(a))
	var n: int = raiser.raise(Vector3(1, 0, 1))
	_check("open ground: the one 11 m away hears it, the one 13 m away does not (%d warned)" % n, n == 1 and heard.size() == 1 and heard[0] == near)
	_check("the raiser does not warn itself", not heard.has(raiser))
	near.free()
	far.free()

	var wall := _make_wall(2.5)
	var behind_5 := _make_alarm(Vector3(5, SKY, 0))
	var behind_7 := _make_alarm(Vector3(7, SKY, 0))
	var open_7 := _make_alarm(Vector3(-7, SKY, 0))
	# The wall joins the physics space only on the next physics frame.
	await _frames(2)
	heard.clear()
	for a in [behind_5, behind_7, open_7]:
		a.alarm_received.connect(func(_p: Vector3, _f: Node3D) -> void: heard.append(a))
	raiser.raise_cooldown_left = 0.0
	raiser.raise(Vector3.ZERO)
	_check("through a wall: heard at 5 m", heard.has(behind_5))
	_check("through a wall: not heard at 7 m (beyond 12 x 0.5)", not heard.has(behind_7))
	_check("no wall: heard at 7 m", heard.has(open_7))

	heard.clear()
	open_7.enabled = false
	raiser.raise_cooldown_left = 0.0
	behind_5.receive_cooldown_left = 0.0
	raiser.raise(Vector3.ZERO)
	_check("a switched-off alarm hears nothing", not heard.has(open_7) and heard.has(behind_5))
	open_7.enabled = true
	raiser.enabled = false
	raiser.raise_cooldown_left = 0.0
	_check("a switched-off alarm raises nothing", raiser.raise(Vector3.ZERO) == 0)
	for a in [raiser, behind_5, behind_7, open_7, wall]:
		a.free()


## 5 s between two alarms from the same enemy, and 5 s before a warned enemy listens again.
func _test_cooldowns() -> void:
	Engine.time_scale = FAST
	var a := _make_alarm(Vector3(0, SKY, 0))
	var b := _make_alarm(Vector3(4, SKY, 0))
	var c := _make_alarm(Vector3(8, SKY, 0))
	var b_heard := [0]
	b.alarm_received.connect(func(_p: Vector3, _f: Node3D) -> void: b_heard[0] += 1)
	_check("first alarm warns both others", a.raise(Vector3.ZERO) == 2)
	_check("raised again at once: nothing (raise cooldown)", a.raise(Vector3.ZERO) == 0)
	c.raise(Vector3.ZERO)
	_check("another enemy's alarm right after: b does not listen (receive cooldown)", b_heard[0] == 1)
	await _frames(_frames_for(4.5))
	_check("4.5 s later: still cooling down", a.raise(Vector3.ZERO) == 0)
	await _frames(_frames_for(0.7))
	_check("after 5 s: a raises again and b hears it", a.raise(Vector3.ZERO) >= 1 and b_heard[0] == 2)
	for n in [a, b, c]:
		n.free()


## A sees the player close by and chases: B, out of sight of the player, runs there at chase
## speed and passes nothing on; once B sees the player itself it chases and raises its own.
## A, chasing, does not leave the chase for B's alarm.
func _test_bug_warns_bug() -> void:
	Engine.time_scale = FAST
	player.global_position = Vector3(0, 0, -2.5)
	var b := await _make_bug(Vector3(8, 0, 2), [Vector3(8, 0, 2), Vector3(8, 0, 6)], PI)  # looking +Z, away
	var a := await _make_bug(Vector3(0, 0, 0), [], 0.0)  # looking -Z, at the player
	var used := await _frames_until(func() -> bool: return a.states.has(&"Chase"), 60)
	_check("A sees the player: Chase after %.1f s" % _seconds(used), a.states.has(&"Chase"))
	_check("A raised one alarm, on entering Chase", a.raised_in == [&"Chase"])
	_check("B is warned: Investigate", _state(b) == &"Investigate")
	_check("B had not seen the player itself", not b.bug.perception.is_alerted)
	var top_speed := [0.0]
	var start_distance := _flat(b.bug.global_position, player.global_position)
	used = await _frames_until(func() -> bool:
		top_speed[0] = maxf(top_speed[0], b.bug.navigation.get_speed())
		return b.states.has(&"Chase"), _frames_for(10.0))
	_check("B runs at chase speed (top %.1f m/s, patrol is %.1f)" % [top_speed[0], b.bug.patrol_speed()], top_speed[0] > b.bug.patrol_speed() + 0.5)
	_check("B passed nothing on while it had not seen the player", not b.raised_in.has(&"Investigate"))
	_check("B gets there, sees the player and chases after %.1f s (from %.1f m)" % [_seconds(used), start_distance], b.states.has(&"Chase"))
	_check("B raises its own alarm once it chases", b.raised_in == [&"Chase"])
	_check("A stays on the chase (no Investigate after B's alarm)", not a.states.slice(a.states.find(&"Chase")).has(&"Investigate"))
	_free_bug(a)
	_free_bug(b)
	player.global_position = park


## An alarm about a spot behind the closed Core gate: the Bug runs, finds no path, gives up
## and patrols on. It never stands frozen.
func _test_unreachable_spot() -> void:
	Engine.time_scale = FAST
	var e := await _make_bug(Vector3(-6, 0, 6), [Vector3(-6, 0, 6), Vector3(6, 0, 6)])
	await _frames(30)
	var raiser := _make_alarm(e.bug.global_position + Vector3(1, 0, 0))
	var before: int = e.states.size()
	raiser.raise(Vector3(0, 0, 24))
	var done := func() -> bool: return e.states.slice(before).has(&"Patrol")
	var used := await _frames_until(done, _frames_for(10.0))
	_check("alarm behind a closed gate: Investigate, then back to Patrol in %.1f s" % _seconds(used), e.states.slice(before).has(&"Investigate") and done.call())
	_check("because no path was found", e.no_path >= 1)
	var from: Vector3 = e.bug.global_position
	await _frames(60)
	_check("and it walks on (%.1f m)" % _flat(e.bug.global_position, from), _flat(e.bug.global_position, from) > 1.0)
	raiser.free()
	_free_bug(e)


## A dead Bug's alarm is off: it neither raises nor hears.
func _test_dead_bug() -> void:
	Engine.time_scale = 1.0
	var e := await _make_bug(Vector3(-6, 0, 6), [])
	var heard := [0]
	e.bug.alarm.alarm_received.connect(func(_p: Vector3, _f: Node3D) -> void: heard[0] += 1)
	e.bug.health.take_damage(1000)
	await _frames(2)
	_check("killed: Dead", _state(e) == &"Dead")
	var raiser := _make_alarm(e.bug.global_position + Vector3(1, 0, 0))
	raiser.raise(Vector3.ZERO)
	_check("a dead Bug hears no alarm", heard[0] == 0)
	_check("a dead Bug raises none", e.bug.alarm.raise(Vector3.ZERO) == 0)
	raiser.free()
	_free_bug(e)


## Waits until the navigation map has taken the latest changes (same as test_bug.gd).
func _settle() -> void:
	var it := NavigationServer3D.map_get_iteration_id(map)
	var frames := 0
	while NavigationServer3D.map_get_iteration_id(map) == it and frames < 600:
		await physics_frame
		frames += 1
	for i in 30:
		await physics_frame
