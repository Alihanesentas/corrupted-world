extends SceneTree
## Headless test for NoiseEmitter (3.7): one-shot sounds carry the right position, radius and
## source, repeating sounds keep their interval and follow the actor, and a switched-off
## emitter stays silent.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_noise_emitter.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

var failures := 0
var checks := 0
## Every _check below; fewer means a script error skipped some.
const EXPECTED_CHECKS := 16
## Loaded at run time: compiling it with this script would happen before the Events
## autoload exists.
var emitter_script: GDScript
## Every Events.noise_emitted received: [position, radius, source].
var heard: Array = []


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var events := get_root().get_node("Events")
	events.noise_emitted.connect(_on_noise)
	emitter_script = load("res://components/noise_emitter.gd")
	_test_one_shot()
	await _test_repeating()
	_test_disabled()
	await _test_debug_ring()
	_check("all %d checks ran (got %d)" % [EXPECTED_CHECKS, checks], checks == EXPECTED_CHECKS)
	print("RESULT: ", "OK" if failures == 0 else "%d FAILED" % failures)
	quit(1 if failures > 0 else 0)


func _check(label: String, ok: bool) -> void:
	checks += 1
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failures += 1


func _on_noise(position: Vector3, radius: float, source: Node3D) -> void:
	heard.append([position, radius, source])


## An actor at (3, 0, -2) with the emitter 0.5 m above its origin.
func _make_actor() -> Array:
	var actor := Node3D.new()
	var emitter = emitter_script.new()  # untyped: NoiseEmitter is loaded at run time
	emitter.position = Vector3(0.0, 0.5, 0.0)
	actor.add_child(emitter)
	get_root().add_child(actor)
	actor.global_position = Vector3(3.0, 0.0, -2.0)
	return [actor, emitter]


func _test_one_shot() -> void:
	var pair := _make_actor()
	var actor: Node3D = pair[0]
	var emitter = pair[1]
	emitter.radius = 6.0
	heard.clear()
	emitter.emit_noise()
	_check("one-shot sends one signal", heard.size() == 1)
	_check("position is the emitter's global position",
		heard[0][0].is_equal_approx(Vector3(3.0, 0.5, -2.0)))
	_check("default radius used", is_equal_approx(heard[0][1], 6.0))
	_check("source defaults to the parent", heard[0][2] == actor)
	heard.clear()
	emitter.emit_noise(10.0)
	_check("radius override used", heard.size() == 1 and is_equal_approx(heard[0][1], 10.0))
	heard.clear()
	emitter.emit_noise(0.0)
	_check("zero radius stays silent", heard.is_empty())
	var other := Node3D.new()
	get_root().add_child(other)
	emitter.source = other
	heard.clear()
	emitter.emit_noise()
	_check("source export overrides the parent", heard[0][2] == other)
	other.queue_free()
	actor.queue_free()


func _test_repeating() -> void:
	var pair := _make_actor()
	var actor: Node3D = pair[0]
	var emitter = pair[1]
	emitter.repeat_interval = 0.1
	heard.clear()
	emitter.start_repeating(5.0)
	_check("repeating sounds at once", heard.size() == 1 and emitter.is_repeating())
	# 33 physics frames at 60 Hz = 0.55 s: one at the start + one every 0.1 s = 6.
	await _physics_frames(33)
	_check("repeats every interval (6 in 0.55 s, got %d)" % heard.size(), heard.size() == 6)
	_check("repeat radius used", heard.all(func(h: Array) -> bool: return is_equal_approx(h[1], 5.0)))
	actor.global_position = Vector3(-4.0, 1.0, 7.0)
	heard.clear()
	await _physics_frames(7)
	_check("repeating follows the actor",
		heard.size() >= 1 and heard[-1][0].is_equal_approx(Vector3(-4.0, 1.5, 7.0)))
	emitter.stop_repeating()
	heard.clear()
	await _physics_frames(15)
	_check("silent after stop_repeating", heard.is_empty() and not emitter.is_repeating())
	actor.queue_free()


func _test_disabled() -> void:
	var pair := _make_actor()
	var actor: Node3D = pair[0]
	var emitter = pair[1]
	emitter.enabled = false
	heard.clear()
	emitter.emit_noise()
	emitter.start_repeating()
	_check("disabled emitter stays silent", heard.is_empty())
	actor.queue_free()


func _test_debug_ring() -> void:
	var pair := _make_actor()
	var actor: Node3D = pair[0]
	var emitter = pair[1]
	emitter.emit_noise()
	_check("no ring when debug_draw is off", emitter.get_child_count() == 0)
	emitter.debug_draw = true
	emitter.debug_draw_time = 0.1
	emitter.emit_noise()
	_check("ring drawn when debug_draw is on", emitter.get_child_count() == 1)
	await create_timer(0.3).timeout
	_check("ring fades and is removed", emitter.get_child_count() == 0)
	actor.queue_free()


func _physics_frames(count: int) -> void:
	for i in count:
		await physics_frame
