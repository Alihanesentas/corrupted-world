extends SceneTree
## Headless test for hit arcs (x, 17 Dec 2026): a one-sided attack only lands on what stands
## inside AttackData.hit_arc around the player's facing. Training dummies stand in a ring
## round the player; every hit of the cable and blade combos is played facing +Z. Single
## hits never land beside (90 deg) or behind; spins (hit_arc 360) may land all round.
## Also checks Hitbox.reaches() on its own.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_hit_arc.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

## Everything that touches Events is loaded at run time and kept untyped.

const ANGLES := [0, 60, 90, 120, 150, 180, -150, -120, -90, -60]

var failures := 0
var hits := {}


func _init() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		failures += 1


func _run() -> void:
	# Hitbox.reaches on its own.
	var origin := Node3D.new()
	root.add_child(origin)
	var box = load("res://components/hitbox.gd").new()
	root.add_child(box)
	box.arc_origin = origin
	box.arc_degrees = 160.0
	_check("in front is reached", box.reaches(Vector3(0, 0, 2)))
	_check("70 deg to the side is reached", box.reaches(Vector3(sin(deg_to_rad(70.0)), 0, cos(deg_to_rad(70.0)))))
	_check("90 deg to the side is not", not box.reaches(Vector3(1, 0, 0)))
	_check("behind is not", not box.reaches(Vector3(0, 0, -2)))
	box.arc_degrees = 360.0
	_check("a 360 arc reaches behind", box.reaches(Vector3(0, 0, -2)))

	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var floor_box := BoxShape3D.new()
	floor_box.size = Vector3(60, 1, 60)
	shape.shape = floor_box
	shape.position = Vector3(0, -0.5, 0)
	floor_body.add_child(shape)
	root.add_child(floor_body)
	var player = load("res://player/player.tscn").instantiate()
	root.add_child(player)
	player.global_position = Vector3(0, 0.05, 0)
	for angle in ANGLES:
		var dummy = load("res://combat/training_dummy.tscn").instantiate()
		root.add_child(dummy)
		dummy.global_position = Vector3(sin(deg_to_rad(angle)), 0, cos(deg_to_rad(angle))) * 1.8
		dummy.get_node("HealthComponent").max_hp = 100000
		dummy.get_node("HealthComponent").current_hp = 100000
		dummy.get_node("Hurtbox").hit.connect(func(_h) -> void: hits[angle] = true)
	for i in 20:
		await physics_frame

	for weapon_name in ["data_cable", "kill_blade"]:
		var weapon = load("res://combat/weapons/%s.tres" % weapon_name)
		player.get_node("WeaponInventory").equip(weapon, 0)
		for k in weapon.chain.size():
			var attack = weapon.chain[k]
			hits.clear()
			player.global_position = Vector3(0, 0.05, 0)
			player.rotation.y = 0.0
			player.combat.tracker.step = k
			player.combat.tracker.last_weapon = weapon
			player.combat._window_end_ms = Time.get_ticks_msec() + 100000
			player.state_machine.transition_to(&"Attack", {"slot": 0})
			var end := Time.get_ticks_msec() + 1500
			while Time.get_ticks_msec() < end:
				player.rotation.y = 0.0  # keep facing +Z (no mouse here)
				await physics_frame
			player.combat.cancel_attack()
			player.state_machine.transition_to(&"Idle")
			for i in 30:
				await physics_frame
			var outside: Array = []
			for angle in hits:
				if absf(angle) > attack.hit_arc * 0.5:
					outside.append(angle)
			_check("%s lands only inside its %d deg arc (hit %s)" % [attack.id, attack.hit_arc, hits.keys()],
					outside.is_empty())
			if attack.hit_arc < 360.0:
				_check("%s hits the one in front" % attack.id, hits.has(0))

	print("DONE, failures: %d" % failures)
	quit(1 if failures > 0 else 0)
