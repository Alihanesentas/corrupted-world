extends SceneTree
## Headless test for SkillFx (x, 18 Dec 2026): it finds the player's PlayerSkills by itself;
## each skill plays its own sound and look: Cache Dash a speed-line trail, Ping sonar rings
## and a "!" tag over what it found, Defrag Sweep a floor wave, chunk sprays and extra
## hitstop on its hits; Firewall and Kill -9 (by id, they come with PR #85) a screen flash
## and slow motion. A normal hit gets nothing extra and an unknown skill id breaks nothing.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_skill_fx.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

const PLAYER_PATH := "res://player/player.tscn"
const DUMMY_PATH := "res://combat/training_dummy.tscn"
const FX_PATH := "res://combat/vfx/skill_fx.gd"

var failures := 0
var sounds: Array = []


func _init() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		failures += 1


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _tap(action: StringName) -> void:
	for pressed: bool in [true, false]:
		var ev := InputEventAction.new()
		ev.action = action
		ev.pressed = pressed
		Input.parse_input_event(ev)
		Input.flush_buffered_events()


## Nodes under root whose script has the class name `class_name_`.
func _count(class_name_: String) -> int:
	var n := 0
	for node in root.find_children("*", "", true, false):
		var script: Script = node.get_script()
		if script and script.get_global_name() == class_name_:
			n += 1
	return n


func _skill(id: StringName) -> SkillData:
	var data := SkillData.new()
	data.id = id
	return data


func _run() -> void:
	var prog: Node = root.get_node("Progression")
	var regions: Node = root.get_node("RegionState")
	var events: Node = root.get_node("Events")
	var time: Node = root.get_node("GameTime")
	var sfx: Node = root.get_node("Sfx")
	prog.reset()
	regions.reset()
	sfx.played.connect(func(sound: StringName, _at: Variant) -> void: sounds.append(sound))

	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80, 1, 80)
	shape.shape = box
	shape.position = Vector3(0, -0.5, 0)
	floor_body.add_child(shape)
	root.add_child(floor_body)

	var fx: Node = (load(FX_PATH) as GDScript).new()
	root.add_child(fx)
	var player: Node = (load(PLAYER_PATH) as PackedScene).instantiate()
	root.add_child(player)
	player.global_position = Vector3(0, 0.05, 0)
	await _frames(5)
	var skills: Node = player.get_node_or_null(^"PlayerSkills")
	_check("finds the player's PlayerSkills (added late)", skills != null and fx._skills == skills)
	for region: StringName in [&"memory", &"network", &"storage"]:
		events.region_repaired.emit(region)
	await _frames(2)

	var dummy: Node = (load(DUMMY_PATH) as PackedScene).instantiate()
	root.add_child(dummy)
	dummy.global_position = Vector3(2.0, 0.05, 0.0)
	await _frames(3)

	# --- Defrag Sweep (skill 3) ---
	_tap(&"skill_3")
	await _frames(3)
	_check("sweep: its sound", sounds.has(&"skill_sweep"))
	_check("sweep: floor waves", _count("Shockwave") >= 1)
	_check("sweep: chunk spray on the hit", _count("GlyphBurst") >= 2)
	_check("sweep: extra hitstop running", time.is_slowed())
	time.clear()
	await _frames(20)

	# --- Ping (skill 2) ---
	_tap(&"skill_2")
	await _frames(3)
	_check("ping: its sound", sounds.has(&"skill_ping"))
	_check("ping: a '!' tag over the dummy it found", _count("ScreenTag") == 1)
	var sweep_waves_gone := _count("Shockwave") <= 1
	await create_timer(0.2, true, false, true).timeout
	_check("ping: two rings", sweep_waves_gone and _count("Shockwave") >= 2)

	# --- Cache Dash (skill 1) ---
	_tap(&"skill_1")
	await _frames(4)
	_check("dash: its sound", sounds.has(&"skill_dash"))
	_check("dash: speed-line trail running", _count("GlyphTrail") == 1)
	var bars := 0
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var parent_script: Script = node.get_parent().get_script()
		if parent_script and parent_script.get_global_name() == "GlyphTrail":
			bars += 1
	_check("dash: trail drops bars", bars >= 2)
	await create_timer(1.0).timeout
	_check("dash: trail frees itself", _count("GlyphTrail") == 0)

	# --- Big skills by id (Firewall, Kill -9 come with PR #85) ---
	time.clear()
	fx.play_skill(_skill(&"firewall"))
	await process_frame
	_check("firewall: screen flash", _count("SkillFlash") == 1)
	_check("firewall: slow motion", time.is_slowed() and Engine.time_scale < 0.5)
	_check("firewall: its sound", sounds.has(&"skill_wall"))
	await create_timer(0.6, true, false, true).timeout
	_check("flash frees itself, speed back", _count("SkillFlash") == 0 and not time.is_slowed())
	fx.play_skill(_skill(&"kill_nine"))
	await process_frame
	_check("kill_nine: flash, slow motion, sound", _count("SkillFlash") == 1 and time.is_slowed() \
		and sounds.has(&"skill_kill"))
	time.clear()

	# --- Others ---
	var plain := Hitbox.new()
	_check("a normal hitbox is no skill", fx.skill_of(plain) == null)
	plain.free()
	_check("skill_of finds the skill of its hitbox", fx.skill_of(skills.get_node(^"Ping/Hitbox")) != null)
	var before := sounds.size()
	fx.play_skill(_skill(&"not_a_skill"))
	_check("unknown id: nothing played, no error", sounds.size() == before)
	_finish()


func _finish() -> void:
	Engine.time_scale = 1.0
	print("DONE: %s" % ("all passed" if failures == 0 else "%d failed" % failures))
	quit(1 if failures > 0 else 0)
