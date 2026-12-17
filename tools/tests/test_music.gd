extends SceneTree
## Headless test for the adaptive music (10.1, 10.2): the bus layout has Music and SFX;
## the Music autoload holds eight synced stems; calm play is a quieter pad + hats; hits
## raise heat and bring the beat in layer by layer; heat climbs slowly (crescendo: the
## riser plays meanwhile, the low-pass opens) and holds, then falls; enemies fighting the
## player keep a heat floor; talks and puzzles play the calm layer unless enemies fight;
## low health adds the danger layer; pause muffles; death fades down; the menu phase plays
## only the menu loop; set_boss keeps full heat; duck pulls the mix down for a moment.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_music.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

## The autoloads are used through root.get_node and kept untyped.

var failures := 0
var music
var events
var game_state


func _init() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		failures += 1


func _settle(seconds: float = 1.5) -> void:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		await process_frame


func _v(layer: StringName) -> float:
	return music.volumes[layer]


func _run() -> void:
	music = root.get_node(^"Music")
	events = root.get_node(^"Events")
	game_state = root.get_node(^"GameState")
	music.fade_speed = 50.0  # near-instant fades keep the test short
	var rules = music.heat_rules
	rules.rise_speed = 50.0  # instant heat, except in the crescendo checks
	rules.fall_speed = 50.0

	_check("Music and SFX buses exist", AudioServer.get_bus_index(&"Music") >= 0 and AudioServer.get_bus_index(&"SFX") >= 0)
	_check("eight synced stems", music._sync.stream_count == 8)
	_check("music bus is quieter by default (%.0f dB)" % AudioServer.get_bus_volume_db(AudioServer.get_bus_index(&"Music")),
			AudioServer.get_bus_volume_db(AudioServer.get_bus_index(&"Music")) <= -8.0)
	_check("stems loop", music.stems.all(func(s: AudioStream) -> bool: return s.get("loop") == true))

	game_state.change_state(game_state.Phase.PLAYING)
	await _settle(0.3)
	_check("calm: pad at the calm gain", absf(_v(&"pad") - music.mix.calm_gain) < 0.05)
	_check("calm: hats quiet", _v(&"perc") < music.mix.explore_perc + 0.01 and _v(&"perc") > 0.1)
	_check("calm: no puzzle layer", _v(&"puzzle") < 0.01)
	await _settle(1.0)  # the low-pass glides
	_check("calm: low-pass partly closed (%.0f Hz)" % music._cutoff, music._cutoff < 6000.0)
	_check("calm: no kick, bass, lead, danger", _v(&"kick") + _v(&"bass") + _v(&"lead") + _v(&"danger") < 0.01)
	_check("calm: no menu loop", _v(&"menu") < 0.01)

	var hitbox = load("res://components/hitbox.gd").new()
	var hurtbox = load("res://components/hurtbox.gd").new()
	root.add_child(hitbox)
	root.add_child(hurtbox)
	for i in 2:
		events.hit_landed.emit(hitbox, hurtbox, false)
	await _settle(0.3)
	_check("a few hits bring the kick in (heat %.2f)" % music.heat, _v(&"kick") > 0.5 and _v(&"lead") < 0.01)
	for i in 3:
		events.hit_landed.emit(hitbox, hurtbox, true)
	await _settle(0.3)
	_check("kills bring bass and lead in (heat %.2f)" % music.heat, _v(&"bass") > 0.9 and _v(&"lead") > 0.9)
	_check("pad steps back in a fight", _v(&"pad") < 0.8)
	await _settle(1.0)
	_check("low-pass open in a hot fight (%.0f Hz)" % music._cutoff, music._cutoff > 15000.0)
	var hot: float = music.heat
	await _settle(0.5)
	_check("heat holds right after the fight", is_equal_approx(music.heat, hot))
	rules.hold = 0.0
	rules.decay = 5.0
	await _settle(0.5)
	_check("heat falls after the hold", music.heat < 0.05)
	rules.hold = 4.0
	rules.decay = 0.12

	# Crescendo: heat climbs slowly toward the goal while the riser builds.
	rules.rise_speed = 0.3
	for i in 3:
		events.hit_landed.emit(hitbox, hurtbox, true)
	await _settle(0.3)
	_check("crescendo: heard heat lags the goal (%.2f < %.2f)" % [music.heat, rules.goal], music.heat < rules.goal - 0.3)
	_check("crescendo: the riser plays while climbing", _v(&"swell") > 0.5)
	rules.rise_speed = 50.0
	await _settle(0.3)
	_check("crescendo: riser gone once heat arrives", _v(&"swell") < 0.05)
	rules.reset()
	await _settle(0.3)

	# Enemy count: fake enemies with the signals EngagedEnemies hooks.
	var fakes := []
	for i in 3:
		var enemy := Node3D.new()
		enemy.add_to_group(&"enemy")
		var eyes := Node3D.new()
		eyes.name = "Perception"
		eyes.add_user_signal("target_spotted", [{"name": "target", "type": TYPE_OBJECT}])
		eyes.add_user_signal("target_lost", [{"name": "last_seen_position", "type": TYPE_VECTOR3}])
		enemy.add_child(eyes)
		var health = load("res://components/health_component.gd").new()
		health.name = "HealthComponent"
		enemy.add_child(health)
		root.add_child(enemy)
		fakes.append(enemy)
	await process_frame
	for enemy in fakes:
		enemy.get_node("Perception").emit_signal("target_spotted", null)
	await _settle(0.3)
	_check("3 enemies on the player: count 3", music.engaged.count == 3)
	_check("3 enemies keep a heat floor (%.2f)" % music.heat, music.heat >= rules.floor_by_count[3] - 0.01)
	fakes[0].get_node("HealthComponent").kill()
	fakes[1].get_node("Perception").emit_signal("target_lost", Vector3.ZERO)
	_check("a death and a lost target count down", music.engaged.count == 1)

	# Puzzles and talks: calm layer, fights win.
	events.dialogue_started.emit(&"guide")
	await _settle(0.3)
	_check("a talk with an enemy on the player stays fight music", not music.is_puzzle())
	fakes[2].queue_free()
	await _settle(0.3)
	_check("talk alone: puzzle layer up", music.is_puzzle() and _v(&"puzzle") > 0.95)
	_check("talk alone: beat ducked to puzzle_duck (%.2f)" % _v(&"kick"), _v(&"kick") <= music.mix.puzzle_duck + 0.01)
	events.dialogue_finished.emit(&"guide")
	await _settle(0.3)
	_check("talk over: puzzle layer gone", _v(&"puzzle") < 0.01)
	music.set_puzzle(true)
	_check("set_puzzle turns it on", music.is_puzzle())
	music.set_puzzle(false)
	_check("and off", not music.is_puzzle())
	fakes[1].queue_free()
	rules.reset()
	music.engaged.reset()

	music.duck(6.0, 0.2)
	_check("duck pulls the mix down", music._duck_db <= -5.9)
	await _settle(0.4)
	_check("and lets it back", music._duck_db > -0.1)

	events.player_health_changed.emit(20, 100)
	await _settle(1.0)
	_check("low health: danger layer", _v(&"danger") > 0.95)
	_check("low health: low-pass closes", music._cutoff < 5000.0)
	events.player_health_changed.emit(100, 100)
	await _settle(1.0)
	_check("healed: danger gone", _v(&"danger") < 0.01)

	game_state.change_state(game_state.Phase.PAUSED)
	await _settle(1.0)
	_check("pause: quieter", _v(&"pad") < 0.5)
	_check("pause: muffled", music._cutoff < 1500.0)
	game_state.change_state(game_state.Phase.PLAYING)

	events.player_died.emit()
	await _settle(0.3)
	_check("death: music fades down", _v(&"pad") <= music.mix.dead_volume + 0.01)
	events.player_respawned.emit(Vector3.ZERO)
	await _settle(0.3)
	_check("respawn: back up", _v(&"pad") > music.mix.calm_gain - 0.05)

	music.set_boss(true)
	await _settle(0.3)
	_check("boss: full heat", _v(&"lead") > 0.9 and _v(&"kick") > 0.9)
	events.takedown_impact.emit(Vector3.ZERO, 2.0, true)
	_check("takedown kill: heat goal full", rules.goal >= 1.0)

	game_state.change_state(game_state.Phase.MENU)
	await _settle(0.3)
	_check("menu: only the menu loop", _v(&"menu") > 0.95 and _v(&"pad") < 0.01)
	_check("menu: a new run starts calm", music.heat == 0.0 and rules.goal == 0.0 and not music.boss)

	game_state.change_state(game_state.Phase.PLAYING)
	print("DONE, failures: %d" % failures)
	quit(1 if failures > 0 else 0)
