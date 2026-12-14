extends SceneTree
## Headless test for Perception (5.1): sight cone, range and walls, the suspicion meter,
## losing a target, and hearing with the hearing multiplier and wall muffling.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_perception.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

## Every _check below; fewer means a script error skipped some.
const EXPECTED_CHECKS := 30
const WORLD_LAYER := 1
const ENEMY_LAYER := 1 << 2  # layer 3
const EYE := Vector3(0.0, 1.2, 0.0)

var failures := 0
var checks := 0
## Loaded at run time: compiling them with this script would happen before the Events
## autoload exists.
var perception_script: GDScript
var enemy_data_script: GDScript
var events: Node
var target: Node3D


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	events = get_root().get_node("Events")
	perception_script = load("res://ai/perception.gd")
	enemy_data_script = load("res://enemies/enemy_data.gd")
	target = Node3D.new()
	get_root().add_child(target)
	_test_data_copy()
	await _test_sight()
	_test_suspicion()
	await _test_hearing()
	await _test_real_timer()
	_test_debug_draw()
	_check("all %d checks ran (got %d)" % [EXPECTED_CHECKS, checks], checks == EXPECTED_CHECKS)
	print("RESULT: ", "OK" if failures == 0 else "%d FAILED" % failures)
	quit(1 if failures > 0 else 0)


func _check(label: String, ok: bool) -> void:
	checks += 1
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failures += 1


## An enemy at the origin looking along -Z, with its Perception at eye height.
## Physics processing is off so the tests can tick it by hand.
func _make_perception(configure: Callable = Callable()) -> Array:
	var actor := Node3D.new()
	var p = perception_script.new()  # untyped: Perception is loaded at run time
	p.position = EYE
	p.target = target
	if configure.is_valid():
		configure.call(p)
	actor.add_child(p)
	get_root().add_child(actor)
	p.set_physics_process(false)
	return [actor, p]


## A 4 m wide, 3 m tall wall across the view at the given distance.
func _make_wall(z: float, layer: int) -> StaticBody3D:
	var wall := StaticBody3D.new()
	wall.collision_layer = layer
	wall.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4.0, 3.0, 0.5)
	shape.shape = box
	wall.add_child(shape)
	get_root().add_child(wall)
	wall.global_position = Vector3(0.0, 1.5, z)
	return wall


## Target on the floor at a distance and an angle from straight ahead (degrees, + = right).
func _place_target(distance: float, angle_deg: float = 0.0) -> void:
	var a := deg_to_rad(angle_deg)
	target.global_position = Vector3(sin(a) * distance, 0.0, -cos(a) * distance)


func _ticks(p, count: int) -> void:
	for i in count:
		p._tick(0.1)


func _physics_frames(count: int) -> void:
	for i in count:
		await physics_frame


func _test_data_copy() -> void:
	var data = enemy_data_script.new()
	data.sight_range = 9.0
	data.sight_angle_deg = 60.0
	data.hearing_radius = 11.0
	var pair := _make_perception(func(p) -> void: p.data = data)
	var p = pair[1]
	_check("EnemyData values copied",
		p.sight_range == 9.0 and p.sight_angle_deg == 60.0 and p.hearing_radius == 11.0)
	pair[0].free()


func _test_sight() -> void:
	var pair := _make_perception()
	var p = pair[1]
	await _physics_frames(2)
	_place_target(6.0)
	_check("sees straight ahead at 6 m", p.check_sight())
	_place_target(6.0, 180.0)
	_check("does not see behind", not p.check_sight())
	_place_target(6.0, 50.0)
	_check("does not see 50 deg to the side (half angle 45)", not p.check_sight())
	_place_target(6.0, -40.0)
	_check("sees 40 deg to the side", p.check_sight())
	_place_target(13.0)
	_check("does not see past 12 m", not p.check_sight())
	_place_target(11.5)
	_check("sees at 11.5 m", p.check_sight())
	var wall := _make_wall(-3.0, WORLD_LAYER)
	await _physics_frames(2)
	_place_target(6.0)
	_check("world wall blocks sight", not p.check_sight())
	wall.collision_layer = ENEMY_LAYER
	await _physics_frames(2)
	_check("a body on the enemy layer does not block sight", p.check_sight())
	wall.free()
	pair[0].free()


func _test_suspicion() -> void:
	var pair := _make_perception()
	var p = pair[1]
	var spotted := [0]
	var lost: Array = []
	p.target_spotted.connect(func(_t: Node3D) -> void: spotted[0] += 1)
	p.target_lost.connect(func(pos: Vector3) -> void: lost.append(pos))
	_place_target(2.0)
	_ticks(p, 1)
	_check("noticed at once within 3 m", spotted[0] == 1 and p.is_alerted)
	pair[0].free()

	pair = _make_perception()
	p = pair[1]
	spotted[0] = 0
	p.target_spotted.connect(func(_t: Node3D) -> void: spotted[0] += 1)
	p.target_lost.connect(func(pos: Vector3) -> void: lost.append(pos))
	_place_target(11.0)
	_ticks(p, 3)
	_check("at 11 m not noticed after 0.3 s", spotted[0] == 0 and not p.is_alerted)
	_check("but suspicion is rising (%.2f)" % p.suspicion, p.suspicion > 0.0 and p.suspicion < 1.0)
	_ticks(p, 10)
	_check("noticed at 11 m within 1.3 s, once", spotted[0] == 1 and p.is_alerted)
	_check("last seen position recorded", p.last_seen_position.is_equal_approx(Vector3(0.0, 0.0, -11.0)))

	_place_target(6.0, 180.0)
	_ticks(p, 5)
	_check("not lost after 0.5 s out of sight", lost.is_empty() and p.is_alerted)
	_ticks(p, 7)
	_check("lost after lose_time, with the last seen position",
		lost.size() == 1 and lost[0].is_equal_approx(Vector3(0.0, 0.0, -11.0)) and not p.is_alerted)
	_ticks(p, 4)
	_check("suspicion falls once lost (%.2f)" % p.suspicion, p.suspicion < 1.0)
	pair[0].free()


func _test_hearing() -> void:
	var pair := _make_perception()
	var actor: Node3D = pair[0]
	var p = pair[1]
	var heard: Array = []
	p.noise_heard.connect(func(pos: Vector3, src: Node3D) -> void: heard.append([pos, src]))
	var other := Node3D.new()
	get_root().add_child(other)

	events.noise_emitted.emit(Vector3(0, 0, -4), 5.0, other)
	_check("5 m sound heard at 4 m", heard.size() == 1 and heard[0][0].is_equal_approx(Vector3(0, 0, -4)))
	_check("source and last heard position kept",
		heard[0][1] == other and p.has_heard and p.last_heard_position.is_equal_approx(Vector3(0, 0, -4)))
	heard.clear()
	events.noise_emitted.emit(Vector3(0, 0, -6), 5.0, other)
	_check("5 m sound not heard at 6 m", heard.is_empty())
	p.hearing_radius = 12.0
	events.noise_emitted.emit(Vector3(0, 0, -7), 5.0, other)
	_check("keen ears (12 m = x1.5) hear a 5 m sound at 7 m", heard.size() == 1)
	p.hearing_radius = 8.0
	heard.clear()

	events.noise_emitted.emit(Vector3(0, 0, -6), 10.0, other)
	_check("10 m sound heard at 6 m in the open", heard.size() == 1)
	heard.clear()
	var wall := _make_wall(-3.0, WORLD_LAYER)
	await _physics_frames(2)
	events.noise_emitted.emit(Vector3(0, 0, -6), 10.0, other)
	_check("behind a wall the 10 m sound carries 5 m: not heard at 6 m", heard.is_empty())
	events.noise_emitted.emit(Vector3(0, 0, -4), 10.0, other)
	_check("behind a wall still heard at 4 m", heard.size() == 1)
	wall.free()
	heard.clear()

	events.noise_emitted.emit(Vector3(0, 0, -2), 5.0, actor)
	_check("own sound ignored", heard.is_empty())
	var bug := Node3D.new()
	bug.add_to_group("enemy")
	get_root().add_child(bug)
	events.noise_emitted.emit(Vector3(0, 0, -2), 5.0, bug)
	_check("other enemies' sounds ignored", heard.is_empty())
	bug.free()
	other.free()
	actor.free()


func _test_real_timer() -> void:
	var pair := _make_perception()
	var p = pair[1]
	_place_target(2.0)
	p.set_physics_process(true)
	# 0.1 s interval with a random start: noticed within about 0.2 s.
	await _physics_frames(14)
	_check("ticks on its own in play", p.is_alerted and p.can_see_target)
	pair[0].free()


func _test_debug_draw() -> void:
	var pair := _make_perception()
	_check("no drawing by default", pair[1].get_child_count() == 0)
	pair[0].free()
	pair = _make_perception(func(p) -> void: p.debug_draw = true)
	var p = pair[1]
	var drawer: Node = p.get_child(0) if p.get_child_count() > 0 else null
	_check("debug_draw adds the drawer", drawer != null and drawer.get_child_count() == 3)
	_place_target(2.0)
	_ticks(p, 1)
	_check("cone turns red when alerted",
		drawer != null and drawer._cone_material.albedo_color.is_equal_approx(drawer.alerted_color))
	pair[0].free()
