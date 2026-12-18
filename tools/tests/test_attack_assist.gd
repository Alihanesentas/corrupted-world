extends SceneTree
## Headless test for the soft target lock (AttackAssist, x 17 Dec 2026) with the real player
## and stand-in enemies (a CharacterBody3D in the "enemy" group with a HealthComponent and a
## Hurtbox; the training dummy is a StaticBody3D, which Jolt areas do not see): one a bit off
## the aim and a bit too far is turned to, reached and hit; the same hit without the assist
## misses; a dummy far off the aim is left alone; the one nearer the aim wins; a dead one is
## skipped. No camera in the test, so the "mouse" aim is the body's facing (+Z).
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_attack_assist.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

const PLAYER_PATH := "res://player/player.tscn"
const STAND_IN := "extends CharacterBody3D\nvar health: Node\nvar hits := 0\n"
const EXPECTED_CHECKS := 10

var failures := 0
var checks := 0
var player  # Player
var combat  # PlayerCombat
var assist  # AttackAssist
var dummies: Array = []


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


## Puts the player back at the origin facing +Z and the dummies where asked (angle from +Z
## in degrees, distance in metres); the rest go far away.
func _place(spots: Array) -> void:
	await _frames(60)  # let the last hit and its push end
	player.global_position = Vector3(0, 0.05, 0)
	player.rotation.y = 0.0
	player.velocity = Vector3.ZERO
	player.clear_knockback()
	for i in dummies.size():
		var d = dummies[i]
		d.health.reset()
		d.hits = 0
		if i < spots.size():
			var a := deg_to_rad(spots[i][0])
			d.global_position = Vector3(sin(a), 0, cos(a)) * spots[i][1]
		else:
			d.global_position = Vector3(60 + i * 5, 0, 60)
	await _frames(4)


func _facing_to(node: Node3D) -> float:
	var to: Vector3 = node.global_position - player.global_position
	to.y = 0.0
	return rad_to_deg(player.forward().angle_to(to))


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
	assist = combat.assist
	for i in 2:
		dummies.append(_make_enemy())
	await _place([])

	# 35 degrees off the aim and 3.8 m away: out of the blade's reach and arc as aimed.
	await _place([[35.0, 3.8]])
	_tap(&"attack_light")
	await _frames(3)
	_check("the hit turns to the enemy near the aim (%.1f deg off)" % _facing_to(dummies[0]),
			_facing_to(dummies[0]) < 5.0)
	await _frames(25)
	var d0 = dummies[0]
	_check("the push closes the gap and the hit lands (%d hits)" % d0.hits, d0.hits >= 1)
	var dist: float = Vector2(player.global_position.x - d0.global_position.x,
			player.global_position.z - d0.global_position.z).length()
	_check("the push stops short of the enemy (%.2f m)" % dist, dist > 0.7 and dist < 2.0)

	# Same hit without the assist: it misses.
	assist.enabled = false
	await _place([[35.0, 3.8]])
	_tap(&"attack_light")
	await _frames(28)
	_check("without the assist the same hit misses (%d hits)" % d0.hits, d0.hits == 0)
	assist.enabled = true

	# Far off the aim: left alone, the hit goes where the mouse aims.
	await _place([[80.0, 2.0]])
	_tap(&"attack_light")
	await _frames(3)
	_check("an enemy far off the aim is not picked", assist.target() == null
			and player.forward().angle_to(Vector3(0, 0, 1)) < deg_to_rad(5.0))

	# Two enemies: the one nearer the aim wins over the closer one at the side.
	await _place([[35.0, 1.5], [8.0, 3.5]])
	_tap(&"attack_light")
	await _frames(2)
	_check("the enemy nearer the aim is picked", assist.target() == dummies[1])

	# A dead enemy is skipped.
	await _place([[10.0, 2.5]])
	dummies[0].health.kill()
	_tap(&"attack_light")
	await _frames(2)
	_check("a dead enemy is not picked", assist.target() == null)

	# The boss (group "boss"): picked further out and wider off the aim (B1a: 7 m, 60 deg).
	dummies[0].health.reset()
	await _place([[55.0, 6.5]])
	_tap(&"attack_light")
	await _frames(2)
	_check("a normal enemy at 55 deg and 6.5 m is not picked", assist.target() == null)
	dummies[0].add_to_group(&"boss")
	await _place([[55.0, 6.5]])
	_tap(&"attack_light")
	await _frames(2)
	_check("the boss at 55 deg and 6.5 m is picked", assist.target() == dummies[0])
	await _frames(25)
	var boss_gap: float = Vector2(player.global_position.x - d0.global_position.x,
			player.global_position.z - d0.global_position.z).length()
	_check("the push stops at the boss's edge (%.2f m)" % boss_gap, boss_gap > 2.2 and boss_gap < 3.6)
	dummies[0].remove_from_group(&"boss")

	if checks != EXPECTED_CHECKS:
		print("FAIL expected %d checks, ran %d" % [EXPECTED_CHECKS, checks])
		failures += 1
	print("attack assist: %d checks, %d failed" % [checks, failures])
	quit(1 if failures > 0 else 0)


## Body on the enemy layer (3) with a Hurtbox the player's hits reach (mask: player_hitbox).
func _make_enemy() -> CharacterBody3D:
	var script := GDScript.new()
	script.source_code = STAND_IN
	script.reload()
	var body := CharacterBody3D.new()
	body.set_script(script)
	body.add_to_group(&"enemy")
	body.collision_layer = 4
	body.collision_mask = 0
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 1.6
	var col := CollisionShape3D.new()
	col.shape = capsule
	col.position.y = 0.8
	body.add_child(col)
	var health: Node = load("res://components/health_component.gd").new()
	health.max_hp = 100000
	body.add_child(health)
	body.health = health
	health.damaged.connect(func(_c: int, _m: int) -> void: body.hits += 1)
	var hurtbox: Area3D = load("res://components/hurtbox.gd").new()
	hurtbox.collision_layer = 64
	hurtbox.collision_mask = 16
	hurtbox.health = health
	var hurt_col := CollisionShape3D.new()
	hurt_col.shape = capsule
	hurt_col.position.y = 0.8
	hurtbox.add_child(hurt_col)
	body.add_child(hurtbox)
	root.add_child(body)
	return body
