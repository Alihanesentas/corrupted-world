extends SceneTree
## Headless test for EnemyNavigation (5.2) on the real enemy walk map: a long walk between two
## regions, stop, a target in the air, a closed and an opened door, a blocked corridor (stuck)
## two enemies passing each other (avoidance) and walking around the pushable block, and a
## go_to given before the walk map is filled (scene start).
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_navigation.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

## Loaded at run time, not preloaded: the world holds Interactables, whose script needs
## the Events autoload (architecture.md, tests).
const WORLD_PATH := "res://world/world.tscn"
const NAV := preload("res://world/navigation/world_navigation.tscn")
const BLOCK := preload("res://world/interactables/pushable_block.tscn")
## Every _check below; fewer means a script error skipped some.
const EXPECTED_CHECKS := 27
## Walks run four times faster than real time to keep the test short.
const TIME_SCALE := 4.0
const ENEMY_LAYER := 1 << 2  # layer 3
const MASK := 1 | (1 << 2) | (1 << 8)  # world, enemy, physics_prop

var failures := 0
var checks := 0
var world: Node3D
var nav: Node3D
var map: RID
var start: Vector3


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	world = (load(WORLD_PATH) as PackedScene).instantiate() as Node3D
	root.add_child(world)
	nav = NAV.instantiate() as Node3D
	root.add_child(nav)
	map = (nav.get_node("Main") as NavigationRegion3D).get_navigation_map()
	start = _pos("Navigation/Hub/Markers/PlayerStart")
	# Before _settle on purpose: the walk map is still empty for the first frames.
	await _test_order_before_map()
	await _settle()
	Engine.time_scale = TIME_SCALE

	await _test_long_walk()
	await _test_stop()
	await _test_target_in_air()
	await _test_closed_door()
	await _test_open_door()
	await _test_stuck()
	await _test_avoidance()
	await _test_block_obstacle()

	Engine.time_scale = 1.0
	_check("all %d checks ran (got %d)" % [EXPECTED_CHECKS, checks], checks == EXPECTED_CHECKS)
	print("RESULT: ", "OK" if failures == 0 else "%d FAILED" % failures)
	quit(1 if failures > 0 else 0)


func _check(label: String, ok: bool) -> void:
	checks += 1
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failures += 1


## An enemy-sized capsule with EnemyNavigation, standing at pos. Signals are counted in a
## dictionary: arrived, path_not_found, stuck.
func _make_enemy(pos: Vector3) -> Array:
	var body := CharacterBody3D.new()
	body.collision_layer = ENEMY_LAYER
	body.collision_mask = MASK
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 1.8
	shape.shape = capsule
	shape.position = Vector3(0.0, 0.9, 0.0)
	body.add_child(shape)
	var walker := EnemyNavigation.new()
	body.add_child(walker)
	root.add_child(body)
	body.global_position = pos
	var counts := {"arrived": 0, "path_not_found": 0, "stuck": 0}
	walker.arrived.connect(func() -> void: counts.arrived += 1)
	walker.path_not_found.connect(func() -> void: counts.path_not_found += 1)
	walker.stuck.connect(func() -> void: counts.stuck += 1)
	# The agent joins the body one frame later; let it land on the floor too.
	await _frames(5)
	return [body, walker, counts]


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


## Game seconds for a number of physics frames at the test's time scale.
func _seconds(frames: int) -> float:
	return frames * TIME_SCALE / Engine.physics_ticks_per_second


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## An enemy told where to go on the very first frame, while the map exists but holds no
## polygons yet, must wait for them instead of walking to the world origin.
func _test_order_before_map() -> void:
	var body := CharacterBody3D.new()
	body.collision_layer = ENEMY_LAYER
	body.collision_mask = MASK
	var walker := EnemyNavigation.new()
	body.add_child(walker)
	root.add_child(body)
	var from := _pos("Navigation/Hub/Markers/HelperSpot")
	body.global_position = from
	var target := _pos("Navigation/Hub/Markers/GuideSpot")
	walker.go_to(target, 4.0)
	await physics_frame
	_check("first frame: map not ready yet", not walker.is_map_ready())
	await _frames_until(func() -> bool: return walker.is_map_ready(), 600)
	var agent: NavigationAgent3D = null
	for child in body.get_children():
		if child is NavigationAgent3D:
			agent = child
	await _frames(3)
	_check("then ready", walker.is_map_ready())
	# HelperSpot -> GuideSpot runs along x; the origin is 5 m to the side of that line.
	var aimed := agent.target_position if agent else Vector3.ZERO
	_check("the path goes to the asked target, not the origin (%.2f m off)" % _flat(aimed, target), _flat(aimed, target) < 0.5)
	body.free()


func _test_long_walk() -> void:
	var e := await _make_enemy(start)
	var body: CharacterBody3D = e[0]
	var walker: EnemyNavigation = e[1]
	var target := _pos("Navigation/Memory")
	walker.go_to(target, 4.0)
	var top_speed := [0.0]
	var facing := [1.0]
	var used := await _frames_until(func() -> bool:
		var s := walker.get_speed()
		top_speed[0] = maxf(top_speed[0], s)
		if s > 3.0:
			# How well the body faces where it walks (1 = exactly).
			var walk := Vector3(body.velocity.x, 0.0, body.velocity.z).normalized()
			facing[0] = minf(facing[0], (-body.global_basis.z).dot(walk))
		return e[2].arrived > 0, 900)
	var goal := NavigationServer3D.map_get_closest_point(map, target)
	_check("hub to Memory (~64 m): arrived in %.1f s" % _seconds(used), e[2].arrived == 1)
	_check("ends at the target (%.2f m off)" % _flat(body.global_position, goal), _flat(body.global_position, goal) < 0.8)
	_check("no stuck or path_not_found on the way", e[2].stuck == 0 and e[2].path_not_found == 0)
	_check("walks at the asked speed (top %.2f m/s)" % top_speed[0], top_speed[0] > 3.6 and top_speed[0] < 4.3)
	_check("faces where it walks (worst %.2f)" % facing[0], facing[0] > 0.7)
	_check("has_arrived and no longer moving", walker.has_arrived() and not walker.is_moving())
	body.free()


func _test_stop() -> void:
	var e := await _make_enemy(start)
	var walker: EnemyNavigation = e[1]
	walker.go_to(_pos("Navigation/Memory"), 4.0)
	await _frames(40)
	var was_walking := walker.get_speed() > 3.0
	walker.stop()
	await _frames(20)
	_check("stop(): slows to a standstill", was_walking and walker.get_speed() < 0.05)
	_check("stop(): no arrived signal", e[2].arrived == 0 and not walker.is_moving())
	e[0].free()


func _test_target_in_air() -> void:
	var e := await _make_enemy(start)
	var body: CharacterBody3D = e[0]
	var walker: EnemyNavigation = e[1]
	# A jumping player 3 m above the hub floor.
	walker.go_to(Vector3(0.0, 3.0, -5.0), 4.0)
	await _frames_until(func() -> bool: return e[2].arrived > 0 or e[2].path_not_found > 0, 300)
	_check("target in the air: walks to the floor below and arrives", e[2].arrived == 1)
	_check("ends under it (%.2f m off, y %.2f)" % [_flat(body.global_position, Vector3(0, 0, -5)), body.global_position.y],
		_flat(body.global_position, Vector3(0, 0, -5)) < 0.8 and body.global_position.y < 0.5)
	body.free()


func _test_closed_door() -> void:
	var e := await _make_enemy(start)
	var body: CharacterBody3D = e[0]
	var walker: EnemyNavigation = e[1]
	walker.go_to(_pos("Navigation/Core"), 4.0)
	await _frames(30)
	_check("Core gate closed: path_not_found", e[2].path_not_found == 1 and not walker.is_moving())
	_check("and the enemy stays put (moved %.2f m)" % _flat(body.global_position, start), _flat(body.global_position, start) < 0.3)
	body.free()


func _test_open_door() -> void:
	nav.set_door_open(&"HubCoreGate", true)
	await _settle()
	var e := await _make_enemy(start)
	var body: CharacterBody3D = e[0]
	var walker: EnemyNavigation = e[1]
	walker.go_to(_pos("Navigation/Core"), 4.0)
	var gate_z := _pos("Navigation/Hub/Markers/CoreGate").z + 2.0
	await _frames_until(func() -> bool: return body.global_position.z > gate_z or e[2].path_not_found > 0, 300)
	_check("Core gate open: walks through the gate (z %.1f)" % body.global_position.z, body.global_position.z > gate_z)
	_check("and finds a path", e[2].path_not_found == 0)
	body.free()
	nav.set_door_open(&"HubCoreGate", false)
	await _settle()


func _test_stuck() -> void:
	# A wall across the north corridor that the walk map does not know about.
	var wall := StaticBody3D.new()
	wall.collision_layer = 1
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(8.0, 3.0, 0.5)
	shape.shape = box
	wall.add_child(shape)
	root.add_child(wall)
	wall.global_position = Vector3(0.0, 1.5, -25.0)
	await _frames(2)
	var e := await _make_enemy(Vector3(0.0, 0.0, -21.0))
	var walker: EnemyNavigation = e[1]
	walker.go_to(_pos("Navigation/Memory"), 4.0)
	var used := await _frames_until(func() -> bool: return e[2].stuck > 0, 300)
	# About 1 s to reach the wall, then three 1 s checks (two new paths, then give up).
	_check("blocked corridor: stuck after %.1f s" % _seconds(used), e[2].stuck == 1 and _seconds(used) > 2.5 and _seconds(used) < 6.0)
	_check("stopped after stuck, no arrived", not walker.is_moving() and e[2].arrived == 0)
	await _frames(20)
	_check("stuck only once", e[2].stuck == 1)
	e[0].free()
	wall.free()


func _test_avoidance() -> void:
	var a := await _make_enemy(Vector3(-6.0, 0.0, 0.0))
	var b := await _make_enemy(Vector3(6.0, 0.0, 0.2))
	var body_a: CharacterBody3D = a[0]
	var body_b: CharacterBody3D = b[0]
	(a[1] as EnemyNavigation).go_to(Vector3(6.0, 0.0, 0.0), 3.0)
	(b[1] as EnemyNavigation).go_to(Vector3(-6.0, 0.0, 0.2), 3.0)
	var closest := [100.0]
	var side := [0.0]
	await _frames_until(func() -> bool:
		closest[0] = minf(closest[0], _flat(body_a.global_position, body_b.global_position))
		side[0] = maxf(side[0], maxf(absf(body_a.global_position.z), absf(body_b.global_position.z - 0.2)))
		return a[2].arrived > 0 and b[2].arrived > 0, 400)
	_check("head-on: both arrive", a[2].arrived == 1 and b[2].arrived == 1)
	_check("never inside each other (closest %.2f m)" % closest[0], closest[0] >= 0.75)
	_check("they step aside (%.2f m)" % side[0], side[0] > 0.2)
	_check("no stuck while passing", a[2].stuck == 0 and b[2].stuck == 0)
	body_a.free()
	body_b.free()


func _test_block_obstacle() -> void:
	var block := BLOCK.instantiate() as RigidBody3D
	var obstacle: NavigationObstacle3D = null
	for child in block.get_children():
		if child is NavigationObstacle3D:
			obstacle = child
	_check("pushable block carries a NavigationObstacle3D",
		obstacle != null and obstacle.avoidance_enabled and obstacle.radius >= 0.7)
	# Block straight between the enemy and its target, in the open hub.
	root.add_child(block)
	block.global_position = Vector3(0.0, 0.0, -2.0)
	await _frames(10)
	var block_from := block.global_position
	var e := await _make_enemy(start)
	(e[1] as EnemyNavigation).go_to(Vector3(0.0, 0.0, -8.0), 3.0)
	await _frames_until(func() -> bool: return e[2].arrived > 0 or e[2].stuck > 0, 400)
	_check("enemy gets past the block and arrives", e[2].arrived == 1 and e[2].stuck == 0)
	var shoved := _flat(block.global_position, block_from)
	_check("the puzzle block stays where it was (moved %.2f m)" % shoved, shoved < 0.3)
	e[0].free()
	block.free()


func _pos(path: String) -> Vector3:
	return (world.get_node(path) as Node3D).global_position


## Waits until the navigation map has taken the latest changes (same as test_navmesh.gd).
func _settle() -> void:
	var it := NavigationServer3D.map_get_iteration_id(map)
	var frames := 0
	while NavigationServer3D.map_get_iteration_id(map) == it and frames < 600:
		await physics_frame
		frames += 1
	for i in 30:
		await physics_frame
