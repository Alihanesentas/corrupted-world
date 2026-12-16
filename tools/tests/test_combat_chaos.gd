extends SceneTree
## Headless test for CombatChaos, DataExplosion and the hurt screen (x, 16 Dec 2026):
## a hit on a Bug bleeds and flashes its model; the killing hit hides the model, breaks
## it into chunks and blows up; the blast hurts a Bug nearby through its Hurtbox and
## a worn-down one dies and blows up in turn (chain). The screen flashes on a player
## hit and beats below the low-health share; an explosion kicks the impact screen.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_combat_chaos.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

## Everything that touches Events is loaded at run time and kept untyped.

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


func _count(script_path: String) -> int:
	var n := 0
	for child in root.get_children():
		var script: Script = child.get_script()
		if script and script.resource_path == script_path:
			n += 1
	return n


func _bug(at: Vector3):
	var bug = load("res://enemies/bug/bug.tscn").instantiate()
	bug.position = at
	root.add_child(bug)
	return bug


func _run() -> void:
	var events = root.get_node(^"Events")
	root.get_node(^"GameTime").hit_stop_scale = 1.0
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(40, 1, 40)
	shape.shape = box
	shape.position = Vector3(0, -0.5, 0)
	floor_body.add_child(shape)
	root.add_child(floor_body)
	var chaos = load("res://combat/vfx/combat_chaos.gd").new()
	chaos.explode_delay = 0.0
	chaos.squash_time = 2.0  # headless frames race the real-time tween; slow it so it is seen
	root.add_child(chaos)

	var bug = _bug(Vector3(0, 0, 0))
	var near = _bug(Vector3(2, 0, 0))
	var far = _bug(Vector3(15, 0, 0))
	await _frames(5)
	for b in [bug, near, far]:
		b.get_node("StateMachine").process_mode = Node.PROCESS_MODE_DISABLED  # stand still
	var hitbox = load("res://components/hitbox.gd").new()
	root.add_child(hitbox)
	hitbox.global_position = Vector3(0, 0.5, -1.5)

	var hurtbox = bug.get_node("Hurtbox")
	var model: Node3D = bug.get_node("TakedownTarget").visual
	events.hit_landed.emit(hitbox, hurtbox, false)
	var overlay: StandardMaterial3D = model.get_meta(&"hit_flash_overlay", null)
	_check("a hit puts a glow on the model", overlay != null and overlay.albedo_color.a > 0.5)
	_check("a hit sprays blood", _count("res://combat/vfx/hit_burst.gd") == 1)
	# Real-time tween and a frame may hitch: watch the lowest height over its whole run.
	var home_y: float = model.get_meta(&"hit_flash_scale").y
	var lowest := home_y
	var squash_end := Time.get_ticks_msec() + 300
	while Time.get_ticks_msec() < squash_end:
		lowest = minf(lowest, model.scale.y)
		await process_frame
	_check("a hit squashes the model (%.2f -> %.2f)" % [home_y, lowest], lowest < home_y * 0.95)
	await _frames(20)
	_check("the glow fades", overlay.albedo_color.a < 0.1)

	var near_health = near.get_node("HealthComponent")
	var far_health = far.get_node("HealthComponent")
	var near_hp: int = near_health.current_hp
	bug.get_node("HealthComponent").kill()
	events.hit_landed.emit(hitbox, hurtbox, true)
	_check("the killing hit hides the model", not model.visible)
	_check("the body breaks into chunks", _count("res://combat/vfx/glyph_shatter.gd") == 1)
	await _frames(6)
	_check("the body blows up", _count("res://combat/vfx/data_explosion.gd") == 1)
	_check("the blast hurts a Bug nearby (%d -> %d)" % [near_hp, near_health.current_hp],
			near_health.current_hp < near_hp)
	_check("the blast misses a Bug far away", far_health.current_hp == far_health.max_hp)

	# Chain: the nearby Bug is nearly dead; a blast next to it kills it and it blows up too.
	near_health.current_hp = 1
	var blast = load("res://combat/vfx/data_explosion.gd").new()
	blast.setup(Vector3(1, 0.5, 0), 1.0)
	root.add_child(blast)
	await _frames(8)
	_check("a worn-down Bug dies in the blast", near_health.is_dead())
	_check("and blows up in turn (chain)", _count("res://combat/vfx/data_explosion.gd") >= 3)

	# Hurt screen.
	var hud = load("res://ui/hud/hud.tscn").instantiate()
	root.add_child(hud)
	var flash = hud.get_node("Root/ScreenFlash")
	await _frames(2)
	events.player_health_changed.emit(100, 100)
	events.player_damaged.emit(80, 100)
	events.player_health_changed.emit(80, 100)
	await _frames(2)
	_check("a player hit flashes the screen", flash.visible)
	_check("no heartbeat at 80 %", flash._low_peak == 0.0)
	events.player_damaged.emit(20, 100)
	events.player_health_changed.emit(20, 100)
	_check("heartbeat below the low share", flash._low_peak > 0.0)
	events.player_health_changed.emit(100, 100)
	_check("heartbeat stops when healed", flash._low_peak == 0.0)

	# Impact screen: an explosion bends the picture for a moment, then it is off again.
	var impact = hud.get_node("Root/ImpactFx")
	_check("impact screen is off in calm play", not impact.visible)
	events.explosion_happened.emit(Vector3.ZERO, 1.0)
	_check("an explosion kicks the impact screen", impact.visible and impact._values.y > 0.3)
	var end := Time.get_ticks_msec() + int((impact.fade_seconds + 0.2) * 1000.0)
	while Time.get_ticks_msec() < end:
		await process_frame
	_check("and it fades back off", not impact.visible)

	print("DONE, failures: %d" % failures)
	quit(1 if failures > 0 else 0)
