extends SceneTree
## Headless test for the CombatDirector (x, 17 Dec 2026): turns (at most max_attackers, a gap
## between two), leaving and freed members, the ring (equal angles, turning, feints) and a
## real crowd of 5 Bugs and 2 Worm swarms around a stand-in player on the real map: few
## enemies at the player, the rest waiting on the ring, every bite warned by the AttackTell.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_combat_director.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

const NAV := preload("res://world/navigation/world_navigation.tscn")
const EXPECTED_CHECKS := 20

var failures := 0
var checks := 0
var director_script: Script


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	director_script = load("res://ai/combat_director.gd")
	await _test_turns()
	await _test_one_queue()
	await _test_ring()
	await _test_crowd()
	if checks != EXPECTED_CHECKS:
		print("FAIL expected %d checks, ran %d" % [EXPECTED_CHECKS, checks])
		failures += 1
	print("combat director: %d checks, %d failed" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _check(ok: bool, what: String) -> void:
	checks += 1
	if ok:
		print("PASS ", what)
	else:
		failures += 1
		print("FAIL ", what)


## A bare target with n members standing around it.
func _setup(n: int) -> Array:
	var target := Node3D.new()
	root.add_child(target)
	var director: Node = director_script.call(&"of", target)
	var members: Array[Node3D] = []
	for i in n:
		var m := Node3D.new()
		root.add_child(m)
		m.global_position = Vector3(cos(i * 0.3), 0.0, sin(i * 0.3)) * 5.0  # bunched up
		director.join(m)
		members.append(m)
	return [target, director, members]


func _test_turns() -> void:
	var s := _setup(5)
	var target: Node3D = s[0]
	var director: Node = s[1]
	var members: Array[Node3D] = s[2]
	director.attack_gap = 0.1
	_check(director.try_take_attack(members[0]) and not director.try_take_attack(members[1]),
			"a second turn waits for the gap")
	await create_timer(0.15).timeout
	director.try_take_attack(members[1])
	director.max_attackers = 3
	await create_timer(0.15).timeout
	director.try_take_attack(members[2])
	await create_timer(0.15).timeout
	_check(director.attackers() == 3 and not director.try_take_attack(members[3]),
			"at most max_attackers turns at once")
	director.leave(members[0])
	await create_timer(0.15).timeout
	_check(not director.has_member(members[0]) and director.try_take_attack(members[3]),
			"leaving gives the turn back")
	members[1].free()
	await physics_frame
	await physics_frame
	_check(director.attackers() == 2 and director.members() == 3, "a freed member is forgotten")
	target.free()
	for m in members:
		if is_instance_valid(m):
			m.free()


## One-queue mode for the boss fight (B6, x 18 Dec 2026): one attacker at a time, the gap
## counts from the end of a turn, a waiting boss goes first, and end_queue restores it all.
func _test_one_queue() -> void:
	var s := _setup(2)
	var target: Node3D = s[0]
	var director: Node = s[1]
	var bug: Node3D = s[2][0]
	var boss: Node3D = s[2][1]
	director.attack_gap = 0.35
	director.one_queue(0.2)
	_check(director.try_take_attack(bug) and not director.try_take_attack(boss),
			"one queue: only one attacker at a time")
	await create_timer(0.3).timeout
	_check(not director.try_take_attack(boss), "one queue: a long turn still holds the queue")
	director.release_attack(bug)
	_check(not director.can_attack(boss), "one queue: the gap starts when the turn ends")
	director.ask_priority(boss)
	await create_timer(0.25).timeout
	director.ask_priority(boss)
	_check(not director.can_attack(bug) and director.can_attack(boss),
			"one queue: the waiting boss goes before a Bug")
	director.try_take_attack(boss)
	director.release_attack(boss)
	director.end_queue()
	_check(director.max_attackers == 4 and is_equal_approx(director.attack_gap, 0.35)
			and not director.gap_after_turn, "end_queue restores the old turn settings")
	target.free()
	for m in s[2]:
		m.free()


func _test_ring() -> void:
	var s := _setup(4)
	var target: Node3D = s[0]
	var director: Node = s[1]
	var members: Array[Node3D] = s[2]
	director.orbit_speed_deg = 0.0
	director.max_feinting = 0
	for i in 240:
		await physics_frame
	var angles: Array[float] = []
	for m in members:
		var p: Vector3 = director.slot_for(m)
		angles.append(atan2(p.x, p.z))
	angles.sort()
	var worst := 0.0
	for i in angles.size():
		var gap := wrapf(angles[(i + 1) % angles.size()] - angles[i], 0.0, TAU)
		worst = maxf(worst, absf(gap - TAU / 4.0))
	_check(worst < 0.15, "bunched members spread to equal angles (worst %.2f rad off)" % worst)
	_check(absf(director.slot_for(members[0]).length() - director.ring_radius) < 0.01,
			"a place is ring_radius from the target")
	var before: Vector3 = director.slot_for(members[0])
	director.orbit_speed_deg = 30.0
	for i in 30:
		await physics_frame
	_check(director.slot_for(members[0]).distance_to(before) > 0.5, "the ring turns (circling)")
	director.orbit_speed_deg = 0.0
	director.max_feinting = 1
	director.feint_every = Vector2(0.05, 0.1)
	var closest := 99.0
	var most := 0
	for i in 90:
		await physics_frame
		var feinting := 0
		for m in members:
			closest = minf(closest, director.slot_for(m).length())
			if director.is_feinting(m):
				feinting += 1
		most = maxi(most, feinting)
	_check(closest < director.ring_radius - 0.8 and closest > 1.0, "a feint steps toward the target (%.2f m)" % closest)
	_check(most == 1, "only max_feinting (1) members feint at once")
	target.free()
	for m in members:
		m.free()


func _test_crowd() -> void:
	var world := (load("res://world/world.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(world)
	var nav := NAV.instantiate() as Node3D
	root.add_child(nav)
	var map: RID = (nav.get_node("Main") as NavigationRegion3D).get_navigation_map()
	for i in 60:
		await physics_frame
	var centre := NavigationServer3D.map_get_closest_point(map,
			(world.get_node("Navigation/Hub") as Node3D).global_position)
	var player := _make_player(centre)
	var enemies := _spawn_crowd(map, centre)
	var most_turns := 0
	var close_sum := 0.0
	var wait_sum := 0.0
	var wait_n := 0
	var bites := 0
	var warned := 0
	var tell_on := {}
	var frames := 0
	var director: Node = null
	while frames < 480:
		await physics_frame
		frames += 1
		if director == null:
			director = player.get_node_or_null(^"CombatDirector")
			continue
		var turns := 0
		for e: Node3D in enemies:
			if not is_instance_valid(e):
				continue
			var d := Vector2(e.global_position.x - centre.x, e.global_position.z - centre.z).length()
			if d < 2.0:
				close_sum += 1.0
			if director.has_turn(e):
				turns += 1
			elif director.has_member(e) and frames > 120:
				wait_sum += d
				wait_n += 1
			var showing: bool = e.tell.is_showing()
			var hitbox_on: bool = (e.get_node(^"AttackHitbox") as Hitbox).is_active()
			if hitbox_on and not tell_on.get(e, false) and e.get_meta(&"bite", false) == false:
				bites += 1
				if e.get_meta(&"warned", false):
					warned += 1
			e.set_meta(&"bite", hitbox_on)
			if showing:
				e.set_meta(&"warned", true)
			elif not hitbox_on:
				e.set_meta(&"warned", false)
			tell_on[e] = false
		most_turns = maxi(most_turns, turns)
	_check(director != null and director.members() == enemies.size(),
			"every fighting Bug and Worm joins one director (%d)" % (director.members() if director else 0))
	var limit: int = director.max_attackers if director else 0
	_check(most_turns <= limit, "never more than %d turns at once (most %d)" % [limit, most_turns])
	var close_avg := close_sum / frames
	_check(close_avg < limit + 0.5, "few enemies at the player at once (avg %.1f within 2 m)" % close_avg)
	var wait_avg := wait_sum / maxi(wait_n, 1)
	var ring: float = director.ring_radius if director else 0.0
	_check(wait_avg > ring - 1.2 and wait_avg < ring + 1.2,
			"waiting enemies stand on the ring (avg %.2f m, ring %.1f)" % [wait_avg, ring])
	_check(bites >= 4, "the crowd still bites (%d bites)" % bites)
	_check(warned == bites, "every bite was warned by the tell first (%d of %d)" % [warned, bites])
	player.free()
	world.free()
	nav.free()


func _spawn_crowd(map: RID, centre: Vector3) -> Array[Node3D]:
	var enemies: Array[Node3D] = []
	var bug_scene: PackedScene = load("res://enemies/bug/bug.tscn")
	var worm_scene: PackedScene = load("res://enemies/worm/worm.tscn")
	for i in 5:
		var b := bug_scene.instantiate() as Node3D
		root.add_child(b)
		var a := TAU * i / 5.0
		b.global_position = NavigationServer3D.map_get_closest_point(map, centre + Vector3(cos(a), 0, sin(a)) * 6.0)
		enemies.append(b)
	for s in 2:
		var swarm: Node3D = load("res://enemies/worm/worm_swarm.gd").new()
		var a := PI * s + 0.6
		swarm.position = NavigationServer3D.map_get_closest_point(map, centre + Vector3(cos(a), 0, sin(a)) * 7.0)
		root.add_child(swarm)
		for i in 3:
			var w := worm_scene.instantiate() as Node3D
			w.position = Vector3(cos(TAU * i / 3.0), 0, sin(TAU * i / 3.0)) * 1.2
			swarm.add_child(w)
			enemies.append(w)
	# Everyone notices the player at once, from any side.
	for e in enemies:
		var perception: Node = e.get_node(^"Perception")
		perception.instant_range = 9.0
		perception.sight_angle_deg = 360.0
	return enemies


func _make_player(at: Vector3) -> CharacterBody3D:
	var player := CharacterBody3D.new()
	player.add_to_group("player")
	player.collision_layer = 2
	player.collision_mask = 1
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 1.8
	var shape := CollisionShape3D.new()
	shape.shape = capsule
	shape.position.y = 0.9
	player.add_child(shape)
	var health: Node = load("res://components/health_component.gd").new()
	health.max_hp = 100000
	player.add_child(health)
	var hurtbox: Area3D = load("res://components/hurtbox.gd").new()
	hurtbox.collision_layer = 64
	hurtbox.collision_mask = 32
	hurtbox.health = health
	var hurt_shape := CollisionShape3D.new()
	hurt_shape.shape = capsule
	hurt_shape.position.y = 0.9
	hurtbox.add_child(hurt_shape)
	player.add_child(hurtbox)
	root.add_child(player)
	player.global_position = at
	return player
