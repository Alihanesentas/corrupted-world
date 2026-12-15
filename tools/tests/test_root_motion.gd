extends SceneTree
## Headless test for root motion (RootMotion + Attack state): a hit's clip
## travel moves the body forward, the dash a lot, and a wall still stops it.
## Also: the spin finisher spawns one shockwave per hit pulse (AttackEffects).
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_root_motion.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

## Loaded at run time and kept untyped: compiling it with this script would happen
## before the Events autoload exists.
const PLAYER_PATH := "res://player/player.tscn"

var failures := 0
var player  # Player
var shockwaves := 0


func _init() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		failures += 1


func _tap(action: StringName) -> void:
	for pressed in [true, false]:
		var ev := InputEventAction.new()
		ev.action = action
		ev.pressed = pressed
		Input.parse_input_event(ev)
	Input.flush_buffered_events()


func _box(size: Vector3, pos: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	root.add_child(body)
	body.global_position = pos


## Plays hits with presses queued in each active window until `last_id` ends;
## returns how far the body went during the hit called `measure_id`.
func _combo_travel(measure_id: StringName) -> float:
	var start := Vector3.ZERO
	var travel := 0.0
	_tap(&"attack_light")
	for i in 400:
		await physics_frame
		var current: AttackData = player.combat.current
		if current == null:
			break
		if current.id == measure_id:
			if start == Vector3.ZERO:
				start = player.global_position
			travel = Vector2(player.global_position.x - start.x, player.global_position.z - start.z).length()
		_tap(&"attack_light")  # dropped before active_start, queued after it
	return travel


func _run() -> void:
	_box(Vector3(200, 1, 200), Vector3(0, -0.5, 0))
	player = (load(PLAYER_PATH) as PackedScene).instantiate()
	root.add_child(player)
	player.global_position = Vector3(0, 0.05, 0)
	for i in 30:
		await physics_frame

	root.child_entered_tree.connect(func(node: Node) -> void:
		if node is Shockwave:
			shockwaves += 1)
	var dash := await _combo_travel(&"blade_dash")
	_check("spin finisher spawns 3 shockwaves", shockwaves == 3)
	print("  dash travel %.2f m" % dash)
	_check("dash hit carries the body forward", dash > 2.5)
	_check("travel goes the way the body faces (+Z)", player.global_position.z > 3.0 and absf(player.global_position.x) < 0.3)
	_check("body is on the floor after the combo", player.is_on_floor())

	# A wall 1.5 m ahead stops the dash.
	for i in 60:
		await physics_frame
	var wall_z: float = player.global_position.z + 1.5
	_box(Vector3(10, 4, 0.5), Vector3(0, 2, wall_z + 0.25))
	await _combo_travel(&"blade_dash")
	_check("a wall stops the travel", player.global_position.z < wall_z)

	print("root motion: %d failure(s)" % failures)
	quit(1 if failures > 0 else 0)
