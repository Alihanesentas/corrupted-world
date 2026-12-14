extends SceneTree
## Headless test for hit effects (4.5): a hit on the dummy spawns a HitBurst in
## the level at the dummy, sprayed away from the attacker, with floor stains;
## the killing hit is bigger; bursts free themselves.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_hit_effects.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

## Loaded at run time and kept untyped: compiling it with this script would happen
## before the Events autoload exists.
const DUMMY_PATH := "res://combat/training_dummy.tscn"

var failures := 0


func _init() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		failures += 1


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _bursts() -> Array[HitBurst]:
	var found: Array[HitBurst] = []
	for child in root.get_children():
		if child is HitBurst:
			found.append(child)
	return found


func _hitbox_at(pos: Vector3, damage: int) -> Hitbox:
	var hitbox := Hitbox.new()
	hitbox.collision_layer = 16  # player_hitbox
	hitbox.damage = damage
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.5
	shape.shape = sphere
	hitbox.add_child(shape)
	root.add_child(hitbox)
	hitbox.global_position = pos
	return hitbox


func _run() -> void:
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(30, 1, 30)
	shape.shape = box
	shape.position = Vector3(0, -0.5, 0)
	floor_body.add_child(shape)
	root.add_child(floor_body)

	var dummy = (load(DUMMY_PATH) as PackedScene).instantiate()
	root.add_child(dummy)
	await _frames(5)

	# Attacker on the -Z side, so the spray goes toward +Z.
	var hitbox := _hitbox_at(Vector3(0, 1, -0.6), 10)
	hitbox.set_active(true)
	await _frames(5)
	var bursts := _bursts()
	_check("a hit spawns one burst in the level", dummy.hits == 1 and bursts.size() == 1)
	if bursts.size() == 1:
		var burst := bursts[0]
		_check("burst sits at the dummy", Vector2(burst.global_position.x, burst.global_position.z).length() < 0.6)
		_check("blood sprays away from the attacker", burst.global_basis.z.z > 0.9)
		var stains := 0
		for child in burst.get_children():
			if child is MeshInstance3D and child.mesh is PlaneMesh:
				stains += 1
		_check("stains land on the floor", stains > 0)
		var normal_blood := burst.blood.amount

		# Killing hit: bigger burst.
		hitbox.set_active(false)
		await _frames(3)
		hitbox.damage = 1000
		hitbox.set_active(true)
		await _frames(5)
		var newest := _bursts().filter(func(b: HitBurst) -> bool: return b != burst)
		_check("killing hit spawns a bigger burst", newest.size() == 1 and newest[0].blood.amount > normal_blood)

	# Everything cleans itself up.
	hitbox.set_active(false)
	await create_timer(5.0).timeout
	_check("bursts free themselves", _bursts().is_empty())

	print("hit effects: %d failure(s)" % failures)
	quit(1 if failures > 0 else 0)
