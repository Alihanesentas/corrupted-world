extends SceneTree
## Headless test for the sound effects (4.10, 5.9, 10.3): the Sfx autoload finds every
## sound and its variants; a hit on an enemy plays hit (and kill on the killing one), a
## hit on the player plays hurt; the voice cap stops a pile-up; the player's attacks pick
## light / heavy / lash swings and a dodge whooshes; a Bug and a Worm hooked at runtime get
## an idle loop and call alert / bite / death in their own voices; the ambience picks the
## nearest region. Headless runs skip playback, so the test reads the `played` signal.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_sfx.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

## Autoloads and scripts that touch Events are reached at run time and kept untyped.

var failures := 0
var heard: Array = []


func _init() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		failures += 1


func _heard(sound: String) -> bool:
	return heard.has(StringName(sound))


func _body_with_hurtbox(group: StringName):
	var body := Node3D.new()
	body.add_to_group(group)
	root.add_child(body)
	var hurtbox = load("res://components/hurtbox.gd").new()
	body.add_child(hurtbox)
	hurtbox.owner = body
	return hurtbox


func _run() -> void:
	var sfx = root.get_node(^"Sfx")
	var events = root.get_node(^"Events")
	sfx.played.connect(func(sound: StringName, _at: Variant) -> void: heard.append(sound))

	_check("hit has 3 variants", sfx.variants(&"hit").size() == 3)
	_check("a single-file sound loads (bug_alert)", sfx.variants(&"bug_alert").size() == 1)
	_check("unknown sounds are empty, not errors", sfx.variants(&"nope").is_empty())

	var hitbox = load("res://components/hitbox.gd").new()
	root.add_child(hitbox)
	var enemy_hurt = _body_with_hurtbox(&"enemy")
	var player_hurt = _body_with_hurtbox(&"player")
	events.hit_landed.emit(hitbox, enemy_hurt, false)
	_check("a hit on an enemy plays hit", _heard("hit") and not _heard("kill"))
	events.hit_landed.emit(hitbox, enemy_hurt, true)
	_check("a killing hit plays kill", _heard("kill"))
	events.hit_landed.emit(hitbox, player_hurt, false)
	_check("a hit on the player plays hurt", _heard("hurt"))
	events.takedown_impact.emit(Vector3.ZERO, 2.0, false)
	_check("a takedown blow plays slash", _heard("slash"))

	var ok := 0
	for i in 6:
		if sfx.play(&"boom", Vector3.ZERO):
			ok += 1
	_check("voice cap: %d of 6 booms start (max %d)" % [ok, sfx.max_voices], ok == sfx.max_voices)
	_check("voices() counts them", sfx.voices(&"boom") == sfx.max_voices)

	# Player: hooked at runtime when it enters the tree.
	var player = load("res://player/player.tscn").instantiate()
	root.add_child(player)
	await process_frame
	var sounds = sfx.get_node("PlayerSounds")
	_check("player hooked", sounds.player == player)
	var light := AttackData.new()
	light.next_attack = AttackData.new()
	var heavy := AttackData.new()
	var lash := AttackData.new()
	lash.cable_move = AttackData.CableMove.STAB
	_check("swings: light / heavy / lash", sounds.swing_for(light) == &"swing_light"
			and sounds.swing_for(heavy) == &"swing_heavy" and sounds.swing_for(lash) == &"lash")
	heard.clear()
	_check("hooked to the player's attacks", player.combat.attack_started.is_connected(sounds._on_attack_started))
	sounds._on_attack_started(light)  # not through the signal: the animator would want a real clip
	_check("an attack plays its swing", _heard("swing_light"))
	player.state_machine.state_changed.emit(&"Idle", &"Dodge")
	_check("a dodge whooshes", _heard("dodge"))

	# Enemies: a Bug and a Worm, each in its own voice.
	for kind in ["bug", "worm"]:
		var enemy = load("res://enemies/%s/%s.tscn" % [kind, kind]).instantiate()
		root.add_child(enemy)
		await process_frame
		_check("%s gets an idle voice" % kind, enemy.get_node_or_null("IdleVoice") != null)
		heard.clear()
		enemy.get_node("Perception").target_spotted.emit(player)
		_check("%s alert" % kind, _heard(kind + "_alert"))
		enemy.get_node("StateMachine").state_changed.emit(&"Chase", &"Attack")
		_check("%s bite" % kind, _heard(kind + "_bite"))
		enemy.get_node("HealthComponent").kill()
		_check("%s death" % kind, _heard(kind + "_death"))

	# Ambience: nearest region, a bed per region.
	var ambience = sfx.get_node("Ambience")
	ambience.centres = {"Hub": Vector3.ZERO, "Memory": Vector3(0, 0, -60), "Network": Vector3(60, 0, 0)}
	_check("ambience: nearest region", ambience.nearest(Vector3(0, 0, -45)) == "Memory"
			and ambience.nearest(Vector3(50, 0, 5)) == "Network")
	heard.clear()
	ambience.player = player
	player.global_position = Vector3(55, 0, 0)
	ambience._check()
	_check("ambience: entering a region starts its bed", _heard("amb_network"))
	for bed: String in ambience.beds.values():
		if sfx.variants(StringName(bed)).is_empty():
			_check("bed %s exists" % bed, false)

	print("DONE, failures: %d" % failures)
	quit(1 if failures > 0 else 0)
