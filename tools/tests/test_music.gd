extends SceneTree
## Headless test for the adaptive music (10.1, 10.2): the bus layout has Music and SFX;
## the Music autoload holds six synced stems; calm play is pad + quiet hats; hits raise
## heat and bring the beat in layer by layer; heat holds, then falls; low health adds
## the danger layer and closes the low-pass; pause muffles; death fades down; the menu
## phase plays only the menu loop; set_boss keeps full heat.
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

	_check("Music and SFX buses exist", AudioServer.get_bus_index(&"Music") >= 0 and AudioServer.get_bus_index(&"SFX") >= 0)
	_check("six synced stems", music._sync.stream_count == 6)
	_check("stems loop", music.stems.all(func(s: AudioStream) -> bool: return s.get("loop") == true))

	game_state.change_state(game_state.Phase.PLAYING)
	await _settle(0.3)
	_check("calm: pad full", _v(&"pad") > 0.95)
	_check("calm: hats quiet", absf(_v(&"perc") - music.mix.explore_perc) < 0.05)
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
	var hot: float = music.heat
	await _settle(0.5)
	_check("heat holds right after the fight", is_equal_approx(music.heat, hot))
	music.heat_hold = 0.0
	music.heat_decay = 5.0
	await _settle(0.5)
	_check("heat falls after the hold", music.heat < 0.05)
	music.heat_hold = 4.0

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
	_check("respawn: back up", _v(&"pad") > 0.9)

	music.set_boss(true)
	await _settle(0.3)
	_check("boss: full heat", _v(&"lead") > 0.9 and _v(&"kick") > 0.9)
	events.takedown_impact.emit(Vector3.ZERO, 2.0, true)
	_check("takedown kill: heat full", music.heat >= 1.0)

	game_state.change_state(game_state.Phase.MENU)
	await _settle(0.3)
	_check("menu: only the menu loop", _v(&"menu") > 0.95 and _v(&"pad") < 0.01)
	_check("menu: a new run starts calm", music.heat == 0.0 and not music.boss)

	game_state.change_state(game_state.Phase.PLAYING)
	print("DONE, failures: %d" % failures)
	quit(1 if failures > 0 else 0)
