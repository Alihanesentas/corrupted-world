extends SceneTree
## Combat balance (x, 18 Dec 2026): the heavy attack cycle (AttackPlan), wind-up armor and the
## counter that breaks it, the region difficulty curve, the player's Hurt flinch and the perfect
## dodge's skill refund. Run: godot --headless --path . -s tools/tests/test_combat_balance.gd

const PLAYER_PATH := "res://player/player.tscn"
const BUG_PATH := "res://enemies/bug/bug.tscn"
const EXPECTED_CHECKS := 22

var failures := 0
var checks := 0


func _init() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool) -> void:
	checks += 1
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		failures += 1


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _run() -> void:
	_test_plan()
	_test_regions()
	await _test_armor()
	await _test_player()
	if checks != EXPECTED_CHECKS:
		print("FAIL expected %d checks, ran %d" % [EXPECTED_CHECKS, checks])
		failures += 1
	print("combat balance: %d checks, %d failed" % [checks, failures])
	quit(1 if failures > 0 else 0)


## Two bites, then the lunge, then bites again; the one hitbox takes each attack's numbers.
func _test_plan() -> void:
	var data: Resource = load("res://enemies/bug/bug_data.tres")
	var hitbox: Area3D = load("res://components/hitbox.gd").new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	hitbox.add_child(shape)
	var plan: RefCounted = load("res://ai/attack_plan.gd").new(data, hitbox, shape)
	var order: Array[StringName] = []
	for i in 4:
		order.append(plan.begin().id)
		if i == 2:
			_check("the heavy lunge writes its numbers (damage %d, reach %.1f)" % [hitbox.damage, shape.shape.size.z],
					hitbox.damage == 25 and is_equal_approx(shape.shape.size.z, 2.6))
		plan.finish()
	_check("every third attack is the heavy one (%s)" % [order],
			order == [&"bug_bite", &"bug_bite", &"bug_lunge", &"bug_bite"])
	_check("back to the bite numbers after it (damage %d)" % hitbox.damage, hitbox.damage == 14)
	var body := Node3D.new()
	root.add_child(body)
	_check("a bite has no lunge", plan.lunge_impulse(body) == Vector3.ZERO)
	plan.finish()  # one bite thrown since the lunge: the next is the third, the lunge
	_check("the lunge throws the body forward (-Z)", plan.lunge_impulse(body).z < -6.0)
	body.free()
	hitbox.free()
	var attack_plan: GDScript = load("res://ai/attack_plan.gd")
	var hit: Area3D = load("res://components/hitbox.gd").new()
	_check("outside an attack every hit staggers", attack_plan.staggers(&"Chase", hit))
	_check("mid-attack a normal hit does not", not attack_plan.staggers(&"Attack", hit))
	hit.set_meta(&"breaks_armor", true)
	_check("mid-attack the counter hit does", attack_plan.staggers(&"Attack", hit))
	hit.free()


## Memory keeps the .tres numbers; deeper regions get a stronger copy, the .tres stays as it is.
func _test_regions() -> void:
	var regions: GDScript = load("res://ai/region_difficulty.gd")
	var data: Resource = load("res://enemies/bug/bug_data.tres")
	var hp := {}
	for region: String in ["Memory", "Network", "RecycleBin", "Elsewhere"]:
		var room := Node3D.new()
		room.name = region
		var enemies := Node3D.new()
		room.add_child(enemies)
		var enemy := Node3D.new()
		enemies.add_child(enemy)
		var used: Resource = regions.data_for(enemy, data)
		hp[region] = used.max_hp()
		if region == "RecycleBin":
			_check("Storage side hits harder (%d)" % used.attack_damage(), used.attack_damage() > 14)
		if region == "Memory":
			_check("Memory uses the .tres itself", used == data)
		room.free()
	_check("HP grows with depth (%s)" % [hp], hp["Memory"] == 50 and hp["Network"] == 70 and hp["RecycleBin"] == 80)
	_check("unlisted places keep the base numbers", hp["Elsewhere"] == 50)
	_check("the shared .tres is untouched", data.max_hp() == 50)


## A real Bug: a hit mid-attack hurts but the attack goes on; the counter hit staggers it.
func _test_armor() -> void:
	var room := Node3D.new()
	room.name = "Network"
	root.add_child(room)
	var bug: Node3D = (load(BUG_PATH) as PackedScene).instantiate()
	room.add_child(bug)
	await _frames(2)
	_check("a Bug in Network has 70 HP (%d)" % bug.health.max_hp, bug.health.max_hp == 70)
	var hit: Area3D = load("res://components/hitbox.gd").new()
	hit.damage = 5
	room.add_child(hit)
	bug.state_machine.transition_to(&"Attack")
	await _frames(2)
	bug.hurtbox.hit.emit(hit)
	await _frames(1)
	_check("a normal hit does not cancel the bite (%s)" % bug.state_machine.get_current_name(),
			bug.state_machine.get_current_name() == &"Attack")
	hit.set_meta(&"breaks_armor", true)
	bug.hurtbox.hit.emit(hit)
	await _frames(1)
	_check("the counter hit staggers it (%s)" % bug.state_machine.get_current_name(),
			bug.state_machine.get_current_name() == &"Hit")
	room.queue_free()
	await _frames(2)


## The player flinches on a hit, keeps the shorter i-frames, and a perfect dodge refunds skills.
func _test_player() -> void:
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(50, 1, 50)
	shape.shape = box
	shape.position = Vector3(0, -0.5, 0)
	floor_body.add_child(shape)
	root.add_child(floor_body)
	var player: CharacterBody3D = (load(PLAYER_PATH) as PackedScene).instantiate()
	root.add_child(player)
	player.global_position = Vector3(0, 0.05, 0)
	await _frames(20)
	_check("i-frames are 0.35 s", is_equal_approx(player.health.invulnerable_time, 0.35))
	var hit: Area3D = load("res://components/hitbox.gd").new()
	hit.damage = 10
	root.add_child(hit)
	player.hurtbox.hit.emit(hit)
	_check("a hit on the ground flinches (%s)" % player.state_machine.get_current_name(),
			player.state_machine.get_current_name() == &"Hurt")
	await _frames(16)
	_check("the flinch is over after 0.2 s (%s)" % player.state_machine.get_current_name(),
			player.state_machine.get_current_name() != &"Hurt")
	player.state_machine.transition_to(&"Dodge")
	player.hurtbox.hit.emit(hit)
	_check("a hit never cuts a dodge", player.state_machine.get_current_name() == &"Dodge")

	# Skill refund: a stand-in PlayerSkills with two cooldowns running.
	var skills: Node = load("res://progression/player_skills.gd").new()
	skills.name = "PlayerSkills"
	player.add_child(skills)
	skills._cooldowns[&"ping"] = 3.0
	skills._cooldowns[&"firewall"] = 0.5
	player.get_node(^"PerfectDodge").refund_skills(1.0)
	_check("a perfect dodge takes 1 s off each skill (%s)" % [skills._cooldowns],
			is_equal_approx(skills._cooldowns.get(&"ping", 0.0), 2.0) and skills._cooldowns.get(&"firewall", 0.0) <= 0.0)
	await _frames(2)
	_check("a cooldown pushed below zero is ready", not skills._cooldowns.has(&"firewall"))
