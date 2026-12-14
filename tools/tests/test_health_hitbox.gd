extends SceneTree
## Headless test for HealthComponent, Hitbox and Hurtbox with real physics.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_health_hitbox.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

const PLAYER_HITBOX := 1 << 4  # layer 5
const ENEMY_HITBOX := 1 << 5  # layer 6
const HURTBOX := 1 << 6  # layer 7

var failures := 0


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	_test_health_logic()
	await _test_hit_once_per_activation()
	await _test_team_masks()
	print("RESULT: ", "OK" if failures == 0 else "%d FAILED" % failures)
	quit(1 if failures > 0 else 0)


func _check(label: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failures += 1


func _test_health_logic() -> void:
	var health := HealthComponent.new()
	health.max_hp = 30
	get_root().add_child(health)
	var died_count := [0]
	health.died.connect(func() -> void: died_count[0] += 1)
	_check("starts full", health.current_hp == 30)
	_check("damage applied", health.take_damage(10) and health.current_hp == 20)
	_check("zero damage ignored", not health.take_damage(0))
	health.heal(50)
	_check("heal clamps to max", health.current_hp == 30)
	health.take_damage(100)
	_check("hp never below 0", health.current_hp == 0 and health.is_dead())
	_check("died emitted once", died_count[0] == 1)
	_check("no damage when dead", not health.take_damage(5))
	health.invulnerable_time = 10.0
	health.reset()
	health.take_damage(5)
	_check("i-frames block second hit", not health.take_damage(5) and health.current_hp == 25)
	health.queue_free()


## Builds a hurtbox (with health) and a hitbox at the same spot.
func _make_pair(hurt_mask: int, hit_layer: int) -> Array:
	var health := HealthComponent.new()
	health.max_hp = 100
	var hurtbox = load("res://components/hurtbox.gd").new()  # untyped: Hurtbox uses Events
	hurtbox.collision_layer = HURTBOX
	hurtbox.collision_mask = hurt_mask
	hurtbox.health = health
	hurtbox.add_child(_sphere())
	hurtbox.add_child(health)
	var hitbox := Hitbox.new()
	hitbox.damage = 10
	hitbox.collision_layer = hit_layer
	hitbox.collision_mask = 0
	hitbox.add_child(_sphere())
	get_root().add_child(hurtbox)
	get_root().add_child(hitbox)
	return [hurtbox, hitbox, health]


func _sphere() -> CollisionShape3D:
	var shape := CollisionShape3D.new()
	shape.shape = SphereShape3D.new()
	return shape


func _physics_frames(n: int) -> void:
	for i in n:
		await physics_frame


func _test_hit_once_per_activation() -> void:
	var pair := _make_pair(ENEMY_HITBOX, ENEMY_HITBOX)
	var hitbox: Hitbox = pair[1]
	var health: HealthComponent = pair[2]
	var hits := [0]
	pair[0].hit.connect(func(_h: Hitbox) -> void: hits[0] += 1)
	await _physics_frames(3)
	_check("inactive hitbox does nothing", health.current_hp == 100)
	hitbox.set_active(true)
	await _physics_frames(5)
	_check("active hitbox hits once", health.current_hp == 90 and hits[0] == 1)
	hitbox.set_active(false)
	await _physics_frames(3)
	hitbox.set_active(true)
	await _physics_frames(5)
	_check("re-activation hits again", health.current_hp == 80 and hits[0] == 2)
	for n: Node in pair:
		if n.get_parent() == get_root():
			n.queue_free()


func _test_team_masks() -> void:
	# Player hurtbox listens to enemy hitboxes only; a player hitbox must not hurt it.
	var pair := _make_pair(ENEMY_HITBOX, PLAYER_HITBOX)
	(pair[1] as Hitbox).set_active(true)
	await _physics_frames(5)
	_check("own team's hitbox ignored", (pair[2] as HealthComponent).current_hp == 100)
	for n: Node in pair:
		if n.get_parent() == get_root():
			n.queue_free()
