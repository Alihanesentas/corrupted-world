extends SceneTree
## Headless test for hits moving physics props and the screen shake setting
## (4.7/4.8 additions, decided 19 Dec 2026 by x):
## - an active Hitbox shoves a scrap crate away from it (HitImpulse), a heavier
##   body moves less, a one-sided hit from behind does nothing, an off hitbox
##   does nothing;
## - a finisher's Shockwave throws crates in its radius and leaves far ones alone;
## - Settings.get/set_shake is clamped and saved; CameraRig's shake scales with it.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_hit_physics.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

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


func _crate(at: Vector3, mass: float = 4.0) -> RigidBody3D:
	var crate: RigidBody3D = load("res://world/props/scrap_crate.tscn").instantiate()
	crate.mass = mass
	root.add_child(crate)
	crate.global_position = at
	return crate


## A blade-like hitbox at `at`, switched on after a frame (as attacks do).
func _hitbox(at: Vector3, knockback: float = 4.0) -> Hitbox:
	var hitbox := Hitbox.new()
	hitbox.collision_layer = 16  # player_hitbox
	hitbox.collision_mask = 0
	hitbox.knockback = knockback
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.8
	shape.shape = sphere
	hitbox.add_child(shape)
	root.add_child(hitbox)
	hitbox.global_position = at
	return hitbox


func _flat(v: Vector3) -> float:
	return Vector2(v.x, v.z).length()


func _run() -> void:
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80, 1, 80)
	shape.shape = box
	shape.position = Vector3(0, -0.5, 0)
	floor_body.add_child(shape)
	root.add_child(floor_body)

	# 1. A hit shoves the crate away from the hitbox.
	var crate := _crate(Vector3(0, 0.3, 0))
	await _frames(30)
	var start := crate.global_position
	var hitbox := _hitbox(Vector3(-0.9, 0.3, 0))
	await _frames(2)
	hitbox.set_active(true)
	await _frames(40)
	var moved := crate.global_position - start
	_check("a hit pushes the crate away from the hitbox (%.2f m on x)" % moved.x, moved.x > 0.4)
	_check("the crate does not fly off (%.2f m)" % _flat(moved), _flat(moved) < 4.0)
	hitbox.queue_free()

	# 2. An off hitbox does nothing.
	var still := _crate(Vector3(10, 0.3, 0))
	await _frames(30)
	var still_start := still.global_position
	var off := _hitbox(Vector3(9.1, 0.3, 0))
	await _frames(30)
	_check("an inactive hitbox does not move the crate", _flat(still.global_position - still_start) < 0.02)
	off.queue_free()

	# 3. A heavy body moves less under the same hit.
	var light := _crate(Vector3(20, 0.3, 0), 4.0)
	var heavy := _crate(Vector3(20, 0.3, 6), 20.0)
	await _frames(30)
	var l0 := light.global_position
	var h0 := heavy.global_position
	var h1 := _hitbox(Vector3(19.1, 0.3, 0))
	var h2 := _hitbox(Vector3(19.1, 0.3, 6))
	await _frames(2)
	h1.set_active(true)
	h2.set_active(true)
	await _frames(40)
	var dl := _flat(light.global_position - l0)
	var dh := _flat(heavy.global_position - h0)
	_check("a 5x heavier body moves less (%.2f m vs %.2f m)" % [dh, dl], dh < dl * 0.5)
	h1.queue_free()
	h2.queue_free()

	# 4. A one-sided hit facing away does nothing (Hitbox.reaches).
	var behind := _crate(Vector3(30, 0.3, 0))
	await _frames(30)
	var b0 := behind.global_position
	var attacker := Node3D.new()
	root.add_child(attacker)
	attacker.global_position = Vector3(29.1, 0.3, 0)
	attacker.look_at(Vector3(20, 0.3, 0), Vector3.UP, true)  # +Z faces -X, away from the crate
	var arc := _hitbox(Vector3(29.1, 0.3, 0))
	arc.arc_origin = attacker
	arc.arc_degrees = 90.0
	await _frames(2)
	arc.set_active(true)
	await _frames(30)
	_check("a hit facing away leaves the crate alone", _flat(behind.global_position - b0) < 0.02)
	arc.queue_free()

	# 5. A shockwave throws near crates outwards and leaves far ones.
	var near := _crate(Vector3(-20, 0.3, 1.5))
	var far := _crate(Vector3(-20, 0.3, 8))
	await _frames(30)
	var n0 := near.global_position
	var f0 := far.global_position
	var wave: Shockwave = load("res://combat/vfx/shockwave.tscn").instantiate()
	root.add_child(wave)
	wave.global_position = Vector3(-20, 0.1, 0)
	await _frames(40)
	var dn := near.global_position - n0
	_check("the shockwave throws a near crate outwards (%.2f m)" % dn.z, dn.z > 0.4)
	_check("the shockwave leaves a crate outside its radius", _flat(far.global_position - f0) < 0.02)

	# 6. Shake setting: clamped, saved, scales the camera shake.
	var settings = root.get_node("Settings")
	var old_path: String = settings.path
	settings.path = "user://test_hit_physics_settings.cfg"
	settings.set_shake(1.7)
	_check("shake is clamped to 1", is_equal_approx(settings.get_shake(), 1.0))
	settings.set_shake(0.25)
	_check("shake is saved", is_equal_approx(float(settings.saved_value("video", "shake")), 0.25))
	var rig = load("res://camera/camera_rig.tscn").instantiate()
	var follow := Node3D.new()
	root.add_child(follow)
	rig.target = follow
	root.add_child(rig)
	settings.set_shake(1.0)
	var full := await _peak_offset(rig)
	settings.set_shake(0.0)
	var none := await _peak_offset(rig)
	settings.set_shake(0.5)
	var half := await _peak_offset(rig)
	_check("full shake moves the lens (%.3f)" % full, full > 0.01)
	_check("shake 0 keeps the lens still (%.4f)" % none, none < 0.0001)
	_check("half shake moves it less than full (%.3f < %.3f)" % [half, full], half < full)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(settings.path))
	settings.path = old_path
	settings.load_settings()

	print("DONE, failures: %d" % failures)
	quit(1 if failures > 0 else 0)


## Biggest lens offset over a few frames after a full-trauma kick.
func _peak_offset(rig) -> float:
	rig.trauma = 0.0
	rig.add_trauma(1.0)
	var peak := 0.0
	for i in 12:
		await process_frame
		peak = maxf(peak, absf(rig.camera.h_offset) + absf(rig.camera.v_offset))
	return peak
