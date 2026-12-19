extends SceneTree
## Headless test for the perfect dodge (PerfectDodge, x 17 Dec 2026) with the real player and
## a stand-in enemy hit (a Hitbox on the enemy_hitbox layer, switched on over the spot where
## the player stood): a hit just after the dodge starts is a perfect dodge (no damage, the
## next hit deals double damage and knockback, once); a hit too long after is not; a hit
## without a dodge just hurts; an unused counter runs out.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_perfect_dodge.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

const PLAYER_PATH := "res://player/player.tscn"
const EXPECTED_CHECKS := 10

var failures := 0
var checks := 0
var player  # Player
var combat  # PlayerCombat
var perfect  # PerfectDodge
var bite: Area3D  # Hitbox
var perfects := 0
var counters := 0


func _init() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool) -> void:
	checks += 1
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		failures += 1


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _tap(action: StringName) -> void:
	for pressed in [true, false]:
		var ev := InputEventAction.new()
		ev.action = action
		ev.pressed = pressed
		Input.parse_input_event(ev)
	Input.flush_buffered_events()


## Player back at the origin, idle, full HP; the bite off and over the origin.
func _reset() -> void:
	bite.set_active(false)
	await _frames(70)  # past the dodge cooldown, the i-frames and any counter window
	player.global_position = Vector3(0, 0.05, 0)
	player.velocity = Vector3.ZERO
	player.clear_knockback()
	player.health.reset()
	bite.global_position = Vector3(0, 0.9, 0)
	await _frames(4)


func _run() -> void:
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(200, 1, 200)
	shape.shape = box
	shape.position = Vector3(0, -0.5, 0)
	floor_body.add_child(shape)
	root.add_child(floor_body)
	player = (load(PLAYER_PATH) as PackedScene).instantiate()
	root.add_child(player)
	combat = player.combat
	perfect = player.get_node(^"PerfectDodge")
	perfect.perfect_dodged.connect(func(_h: Variant) -> void: perfects += 1)
	perfect.counter_started.connect(func(_a: Variant) -> void: counters += 1)
	bite = load("res://components/hitbox.gd").new()
	bite.collision_layer = 32
	bite.collision_mask = 0
	bite.damage = 10
	var bite_shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.6
	bite_shape.shape = sphere
	bite.add_child(bite_shape)
	root.add_child(bite)
	await _reset()

	# Dodge, and the enemy hit comes out on the old spot 0.1 s later.
	_tap(&"dodge")
	await _frames(6)
	bite.set_active(true)
	await _frames(3)
	_check("a hit on the spot just left is a perfect dodge", perfects == 1)
	_check("the perfect dodge took no damage", player.health.current_hp == player.health.max_hp)
	_check("the counter is ready", perfect.counter_ready())
	var game_time: Node = root.get_node("GameTime")
	_check("a short slow motion follows (x, 18 Dec)", game_time.is_slowed())
	game_time.clear()  # keep the frame counts below in game time
	bite.set_active(false)
	await _frames(14)  # the dodge ends
	_tap(&"attack_light")
	await _frames(2)
	var normal: int = combat.current.damage if combat.current else 0
	_check("the next hit is a counter with double damage (%d vs %d)" % [combat.hitbox.damage, normal],
			counters == 1 and combat.hitbox.damage == normal * 2)
	_check("the counter is used up", not perfect.counter_ready())

	# The hit comes out long after the dodge started: not perfect.
	await _reset()
	_tap(&"dodge")
	await _frames(30)
	bite.set_active(true)
	await _frames(3)
	_check("a hit 0.5 s after the dodge is not perfect", perfects == 1)

	# No dodge: the hit just hurts.
	await _reset()
	bite.set_active(true)
	await _frames(3)
	_check("without a dodge the hit hurts and is not perfect",
			perfects == 1 and player.health.current_hp < player.health.max_hp)

	# An unused counter runs out.
	await _reset()
	_tap(&"dodge")
	await _frames(6)
	bite.set_active(true)
	await _frames(3)
	bite.set_active(false)
	_check("second perfect dodge", perfects == 2)
	await _frames(int(perfect.counter_window * 60.0) + 10)
	_tap(&"attack_light")
	await _frames(2)
	_check("a hit after the window is not a counter", counters == 1)

	if checks != EXPECTED_CHECKS:
		print("FAIL expected %d checks, ran %d" % [EXPECTED_CHECKS, checks])
		failures += 1
	print("perfect dodge: %d checks, %d failed" % [checks, failures])
	quit(1 if failures > 0 else 0)
