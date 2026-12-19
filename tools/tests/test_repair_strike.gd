extends SceneTree
## Headless test for the repair strike (4.6, x 19 Dec 2026): F winds up for 0.6 s (player
## slowed, no hit yet), then hits only the nearest dummy in front for 2 x the strongest first
## hit of the equipped weapons (x Power) and starts the 8 s cooldown; F is refused while it
## runs; a dodge during the windup cancels it with no cooldown; a whiff costs 1 s; a system
## event's console in front is opened (its [E]) at no cooldown while a plain Interactable
## is left alone; the ring takes the colour of the region light nearby, the hub's grey
## elsewhere.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_repair_strike.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

const PLAYER_PATH := "res://player/player.tscn"
const DUMMY_PATH := "res://combat/training_dummy.tscn"
const CONSOLE_PATH := "res://world/events/event_console.tscn"
const LIGHTING_PATH := "res://world/lighting/world_lighting.tscn"
const EXPECTED_CHECKS := 21

var failures := 0
var checks := 0


func _init() -> void:
	_run.call_deferred()


func _check(label: String, ok: bool) -> void:
	checks += 1
	print(("PASS " if ok else "FAIL ") + label)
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


## The player drops into Fall for a few frames when it spawns or bodies appear near it: F
## only works from Idle or Move, so wait for the landing.
func _wait_idle(machine: Node) -> void:
	for i in 120:
		if machine.get_current_name() == &"Idle":
			return
		await physics_frame


func _dummy(at: Vector3) -> Node:
	var dummy: Node = (load(DUMMY_PATH) as PackedScene).instantiate()
	root.add_child(dummy)
	dummy.global_position = at
	return dummy


func _run() -> void:
	var prog: Node = root.get_node("Progression")
	prog.reset()
	root.get_node("RegionState").reset()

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
	var machine: Node = player.get_node(^"StateMachine")
	await _wait_idle(machine)

	var strike: Node = player.get_node_or_null(^"RepairStrike")
	_check("player has RepairStrike", strike != null)
	if strike == null:
		_finish()
		return
	_check("F may be used from Idle", strike.can_start())

	var facing: Vector3 = player.combat.aim_direction_free()
	facing.y = 0.0
	facing = facing.normalized()
	var at: Vector3 = player.global_position
	var front: Node = _dummy(at + facing * 2.0)
	var front_far: Node = _dummy(at + facing * 2.4 + facing.cross(Vector3.UP) * 1.0)
	var behind: Node = _dummy(at - facing * 1.5)
	await _frames(5)

	print("-- windup and blow")
	await _wait_idle(machine)
	var speed: float = player.max_speed
	_tap(&"repair")
	await _frames(2)
	_check("F starts the windup", strike.is_winding())
	_check("player walks slowly while winding up", is_equal_approx(player.max_speed, speed * strike.windup_speed))
	await create_timer(0.3).timeout
	_check("no hit before the windup ends", front.hits == 0)
	await create_timer(0.6).timeout
	var best := 0
	for slot in 2:
		var weapon = player.combat.weapon_in(slot)
		if weapon and not weapon.chain.is_empty():
			best = maxi(best, weapon.chain[0].damage)
	var expected: int = prog.stats.scale_damage(best * 2)
	_check("nearest front dummy hit once for %d (%d/%d)" % [expected, front.hits, front.last_damage],
		front.hits == 1 and front.last_damage == expected)
	_check("farther front dummy and the one behind untouched", front_far.hits == 0 and behind.hits == 0)
	_check("speed back after the blow", is_equal_approx(player.max_speed, speed))
	_check("8 s cooldown started", strike.cooldown_left() > 7.0 and strike.cooldown_left() <= 8.0)
	_tap(&"repair")
	await _frames(2)
	_check("F refused during the cooldown", not strike.is_winding())

	print("-- cancel by dodge")
	strike._cooldown_left = 0.0
	_check("F starts again after the cooldown", strike.try_start())
	player.get_node(^"StateMachine").transition_to(&"Dodge")
	await _frames(2)
	_check("dodge cancels the windup", not strike.is_winding())
	_check("cancel spends no cooldown", strike.cooldown_left() == 0.0)
	_check("cancel puts the speed back", is_equal_approx(player.max_speed, speed))
	await create_timer(0.6).timeout  # the dodge ends, back to Idle

	print("-- whiff")
	for dummy in [front, front_far]:
		dummy.queue_free()
	await _frames(3)
	var hits_behind: int = behind.hits
	strike.try_start()
	await create_timer(0.8).timeout
	_check("a whiff costs only the 1 s miss cooldown",
		strike.cooldown_left() > 0.0 and strike.cooldown_left() <= strike.miss_cooldown)
	_check("a whiff hits nothing behind", behind.hits == hits_behind)

	print("-- terminal")
	await create_timer(1.1).timeout
	var plain: Area3D = load("res://components/interactable.gd").new()
	var plain_shape := CollisionShape3D.new()
	var plain_sphere := SphereShape3D.new()
	plain_sphere.radius = 0.5
	plain_shape.shape = plain_sphere
	plain.add_child(plain_shape)
	root.add_child(plain)
	plain.global_position = at + facing * 1.2 + Vector3.UP * 0.9
	var plain_used := [0]
	plain.interacted.connect(func(_a: Node3D) -> void: plain_used[0] += 1)
	await _frames(3)
	strike.try_start()
	await create_timer(0.8).timeout
	_check("a plain Interactable (door, pickup) is not opened", plain_used[0] == 0)
	plain.queue_free()
	await create_timer(1.1).timeout

	var console: Node3D = (load(CONSOLE_PATH) as PackedScene).instantiate()
	root.add_child(console)
	console.global_position = at + facing * 1.5
	var opened := [0]
	console.get_node(^"Fix").interacted.connect(func(_a: Node3D) -> void: opened[0] += 1)
	await _frames(3)
	strike.try_start()
	await create_timer(0.8).timeout
	_check("the blow opens the console in front (its [E])", opened[0] == 1)
	_check("opening a terminal costs no cooldown", strike.cooldown_left() == 0.0)
	console.queue_free()

	print("-- region colour")
	var world := Node3D.new()
	root.add_child(world)
	var lighting: Node3D = (load(LIGHTING_PATH) as PackedScene).instantiate()
	lighting.set(&"world", null)
	lighting.set(&"replaced_paths", [])
	root.add_child(lighting)
	await _frames(2)
	var memory: OmniLight3D = lighting.get_node(^"Regions/Memory")
	memory.global_position = Vector3(0, 12, -60)
	var near_ok: bool = strike.region_color(Vector3(3, 0, -58)).is_equal_approx(memory.get(&"calm_color"))
	var hub_ok: bool = strike.region_color(Vector3(0, 0, 30)).is_equal_approx(strike.hub_color)
	_check("ring takes the region's calm colour inside it, grey in the hub", near_ok and hub_ok)

	_finish()


func _finish() -> void:
	_check("all %d checks ran" % EXPECTED_CHECKS, checks + 1 == EXPECTED_CHECKS)
	print("RESULT: %s" % ("OK" if failures == 0 else "%d FAILED" % failures))
	quit(1 if failures else 0)
