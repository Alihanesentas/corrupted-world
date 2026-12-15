extends SceneTree
## Headless test for takedowns (4.14): a hit under the HP threshold staggers the
## enemy and opens the window; the player in reach gets the prompt; interact
## (PlayerTakedown.start) runs the Takedown state, every blow lands, the last
## one shatters and kills; a missed window closes and frees the AI. Every
## takedown's clips must exist on the player model.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_takedown.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

## Loaded at run time and kept untyped: compiling these scripts with this one
## would happen before the Events autoload exists.

var failures := 0
var events: Node
var player
var dummy
var target
var counts := {"opened": 0, "closed": 0, "impacts": 0, "finals": 0, "started": 0}
var prompts := []


func _init() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		failures += 1


func _wait_real(seconds: float) -> void:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		await physics_frame


func _run() -> void:
	events = root.get_node(^"Events")
	var game_time: Node = root.get_node(^"GameTime")
	events.takedown_window_opened.connect(func(_t, _s) -> void: counts.opened += 1)
	events.takedown_window_closed.connect(func(_t) -> void: counts.closed += 1)
	events.takedown_impact.connect(func(_p, _s, final: bool) -> void:
		counts.impacts += 1
		if final:
			counts.finals += 1)
	events.takedown_started.connect(func(_n) -> void: counts.started += 1)
	events.takedown_prompt.connect(func(t, _s) -> void: prompts.append(t))

	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(40, 1, 40)
	shape.shape = box
	shape.position = Vector3(0, -0.5, 0)
	floor_body.add_child(shape)
	root.add_child(floor_body)
	player = load("res://player/player.tscn").instantiate()
	root.add_child(player)
	player.global_position = Vector3(0, 0.05, 0)
	dummy = load("res://combat/training_dummy.tscn").instantiate()
	root.add_child(dummy)
	dummy.global_position = Vector3(0, 0, 2.0)
	target = dummy.get_node(^"TakedownTarget")
	for i in 10:
		await physics_frame

	_check_clips()

	# Above the threshold nothing happens; under it the window opens.
	dummy.health.take_damage(70)
	_check("75% -> 30 HP: no window", target.phase == 0 and counts.opened == 0)
	dummy.health.take_damage(10)
	_check("20 HP: window opens", target.is_open() and counts.opened == 1)
	_check("window slows the game", game_time.is_slowed())
	await physics_frame
	await physics_frame
	_check("player in reach gets the prompt", not prompts.is_empty() and prompts.back() == target)

	var takedown_node = player.takedown
	var all: Array = takedown_node.takedowns.duplicate()
	_check("player has 4 takedowns", all.size() == 4)
	for i in all.size():
		await _run_takedown(takedown_node, all[i], i == 0)
	takedown_node.takedowns.assign(all)

	await _check_missed_window()
	await _check_normal_kill_closes()

	print("\n%s (%d failures)" % ["ALL PASSED" if failures == 0 else "FAILED", failures])
	quit(1 if failures > 0 else 0)


## Every clip a takedown names is on the player; one killing blow, the last.
func _check_clips() -> void:
	var tree: AnimationTree = player.get_node(^"PlayerModel/AnimationTree")
	var missing := []
	var kill_ok := true
	for data in player.takedown.takedowns:
		for beat in data.beats:
			if tree.get_animation(beat.animation) == null:
				missing.append(beat.animation)
		var kills: Array = data.beats.filter(func(b) -> bool: return b.kills)
		kill_ok = kill_ok and kills.size() == 1 and data.beats.back().kills
	_check("every takedown clip exists %s" % [missing], missing.is_empty())
	_check("each takedown has one killing blow, the last", kill_ok)


## One full takedown on the dummy. The first run also checks the details.
func _run_takedown(takedown_node, data, detailed: bool) -> void:
	if not target.is_open():
		dummy.health.reset()
		await physics_frame
		dummy.health.take_damage(80)
	counts.impacts = 0
	counts.finals = 0
	var before: int = counts.started
	var player_hp: int = player.health.current_hp
	takedown_node.takedowns.assign([data])
	var started: bool = takedown_node.start(target)
	_check("%s starts" % data.display_name, started and player.state_machine.get_current_name() == &"Takedown")
	if detailed:
		_check("target locked, window closed", target.phase == 2 and counts.closed >= 1)
		_check("takedown_started sent", counts.started == before + 1)
		var anim_tree: AnimationTree = player.get_node(^"PlayerModel/AnimationTree")
		var slot: StringName = player.get_node(^"PlayerAnimator")._attack_slot
		var clip = (anim_tree.tree_root as AnimationNodeBlendTree).get_node(slot)
		_check("animator plays the first move", clip.animation == data.beats[0].animation)
		player.health.take_damage(30)
		_check("player takes no damage during it", player.health.current_hp == player_hp)
	var end := Time.get_ticks_msec() + 8000
	while player.state_machine.get_current_name() == &"Takedown" and Time.get_ticks_msec() < end:
		await physics_frame
	var blows: int = data.beats.filter(func(b) -> bool: return b.impact_at >= 0.0).size()
	_check("%s: every blow lands (%d/%d)" % [data.display_name, counts.impacts, blows], counts.impacts == blows)
	_check("%s: one killing blow" % data.display_name, counts.finals == 1)
	_check("%s: dummy dead, body hidden" % data.display_name,
		dummy.health.is_dead() and not dummy.get_node(^"Mesh").visible)
	_check("%s: back to Idle" % data.display_name, player.state_machine.get_current_name() == &"Idle")
	var dist: float = Vector2(player.global_position.x, player.global_position.z).distance_to(Vector2(0, 2))
	_check("%s: player stood by the dummy (%.2f m)" % [data.display_name, dist], absf(dist - data.stand_distance) < 0.3)
	if detailed:
		var shatters := root.get_children().filter(func(n) -> bool: return n is GlyphShatter)
		_check("the body shattered into chunks", not shatters.is_empty())
	dummy.health.reset()
	await physics_frame
	_check("%s: reset brings the dummy back" % data.display_name, dummy.get_node(^"Mesh").visible and target.phase == 0)


## No press: the window closes after `window` real seconds and the AI runs again.
func _check_missed_window() -> void:
	var brain := Node.new()
	dummy.add_child(brain)
	target.freeze_nodes.assign([brain])
	dummy.health.take_damage(80)
	_check("frozen while staggered", brain.process_mode == Node.PROCESS_MODE_DISABLED)
	prompts.clear()
	await _wait_real(target.window + 0.25)
	_check("missed window closes", target.phase == 3)
	_check("AI runs again", brain.process_mode == Node.PROCESS_MODE_INHERIT)
	_check("prompt hidden", not prompts.is_empty() and prompts.back() == null)
	dummy.health.take_damage(5)
	_check("no second window this life", not target.is_open() and dummy.health.current_hp == 15)
	_check("start refused without a window", not player.takedown.start(target))
	target.freeze_nodes.clear()
	dummy.health.reset()
	await physics_frame


## Normal hits cannot kill during the window; a kill past i-frames closes it.
func _check_normal_kill_closes() -> void:
	dummy.health.take_damage(80)
	_check("window open again after reset", target.is_open())
	dummy.health.take_damage(50)
	_check("normal hit during the window does nothing", target.is_open() and dummy.health.current_hp == 20)
	dummy.health.kill()
	_check("death during the window closes it", target.phase == 3 and not target.is_open())
