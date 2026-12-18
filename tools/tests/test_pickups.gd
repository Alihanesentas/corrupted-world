extends SceneTree
## Headless test for the pickups (7.6): an XP pickup gives 20 XP through Progression and is
## taken once; a heal pickup gives 25 HP, never above max, and stays while health is full or
## the player is dead; only a Player takes them; a taken pickup shrinks and is freed. Also
## checks that every PickupXP / PickupHeal marker in y's region scenes has its pickup on it.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_pickups.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

const PLAYER_PATH := "res://player/player.tscn"
const XP_PICKUP := "res://world/interactables/xp_pickup.tscn"
const HEAL_PICKUP := "res://world/interactables/heal_pickup.tscn"
## Pickup types are checked by script path: naming the classes here would compile them before
## the autoloads (Events, Progression) exist in --script mode.
const XP_SCRIPT := "res://world/interactables/xp_pickup.gd"
const HEAL_SCRIPT := "res://world/interactables/heal_pickup.gd"
## Region scene -> [XP pickups, heal pickups] expected in its Pickups node.
const REGIONS := {
	"res://world/regions/memory.tscn": [2, 1],
	"res://world/regions/network.tscn": [2, 1],
	"res://world/regions/dead_link.tscn": [1, 0],
	"res://world/regions/quarantine.tscn": [1, 1],
	"res://world/regions/recycle_bin.tscn": [0, 1],
}
## Where the player waits between touches (far from every pickup).
const AWAY := Vector3(0, 0.05, 0)

var failures := 0


func _init() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		failures += 1


func _run() -> void:
	var prog: Node = root.get_node("Progression")
	prog.reset()
	_add_floor()
	var player: Node = await _spawn_player()

	await _xp_pickup(prog, player)
	await _other_body(prog)
	await _heal_pickup(player)
	_region_scenes()

	quit(1 if failures > 0 else 0)


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _add_floor() -> void:
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(60, 1, 60)
	shape.shape = box
	shape.position = Vector3(0, -0.5, 0)
	floor_body.add_child(shape)
	root.add_child(floor_body)


func _spawn_player() -> Node:
	var player: Node = (load(PLAYER_PATH) as PackedScene).instantiate()
	root.add_child(player)
	player.global_position = AWAY
	await _frames(5)
	return player


func _spawn_pickup(path: String, at: Vector3) -> Area3D:
	var pickup := (load(path) as PackedScene).instantiate() as Area3D
	root.add_child(pickup)
	pickup.global_position = at
	return pickup


## True when `node` runs the script at `script_path`.
func _has_script(node: Node, script_path: String) -> bool:
	var script := node.get_script() as Script
	return script != null and script.resource_path == script_path


## Puts `body` on the pickup and gives the physics server time to see the overlap.
func _touch(body: Node3D, pickup: Node3D) -> void:
	body.global_position = pickup.global_position + Vector3(0, 0.05, 0)
	await _frames(4)


func _leave(body: Node3D) -> void:
	body.global_position = AWAY
	await _frames(4)


func _xp_pickup(prog: Node, player: Node) -> void:
	var pickup := _spawn_pickup(XP_PICKUP, Vector3(5, 0, 5))
	await _frames(2)
	_check("XP pickup: XpPickup, 20 XP", _has_script(pickup, XP_SCRIPT) and pickup.get(&"amount") == 20)
	_check("XP pickup: layer 8 (interactable), mask 2 (player)",
		pickup.collision_layer == 1 << 7 and pickup.collision_mask == 1 << 1)
	var taken: Array = []
	pickup.connect(&"collected", func(p: Node) -> void: taken.append(p))

	await _touch(player, pickup)
	_check("touch gives 20 XP", prog.level == 1 and prog.xp == 20)
	_check("collected once, with the player", taken.size() == 1 and taken[0] == player)
	_check("taken and no longer monitoring", pickup.call(&"is_taken") and not pickup.monitoring)

	await _leave(player)
	if is_instance_valid(pickup):
		await _touch(player, pickup)
	_check("a second touch gives nothing", prog.xp == 20 and taken.size() == 1)

	await create_timer(float(pickup.get(&"vanish_time")) + 0.2).timeout
	_check("shrinks away and is freed", not is_instance_valid(pickup))
	await _leave(player)


## A body on the player layer that is not a Player does not take a pickup.
func _other_body(prog: Node) -> void:
	var pickup := _spawn_pickup(XP_PICKUP, Vector3(-5, 0, 5))
	var body := CharacterBody3D.new()
	body.collision_layer = 1 << 1
	var shape := CollisionShape3D.new()
	shape.shape = CapsuleShape3D.new()
	shape.position = Vector3(0, 1, 0)
	body.add_child(shape)
	root.add_child(body)
	body.global_position = Vector3(-5, 20, -5)
	await _frames(2)
	var xp_before: int = prog.xp
	await _touch(body, pickup)
	_check("a non-Player body does not take it", not pickup.call(&"is_taken") and prog.xp == xp_before)
	body.queue_free()
	pickup.queue_free()
	await _frames(2)


func _heal_pickup(player: Node) -> void:
	var health: Node = player.get(&"health")
	var pickup := _spawn_pickup(HEAL_PICKUP, Vector3(5, 0, -5))
	await _frames(2)
	_check("heal pickup: HealPickup, 25 HP", _has_script(pickup, HEAL_SCRIPT) and pickup.get(&"amount") == 25)

	health.current_hp = health.max_hp
	await _touch(player, pickup)
	_check("full health: not taken, HP unchanged",
		not pickup.call(&"is_taken") and is_instance_valid(pickup) and health.current_hp == health.max_hp)
	await _leave(player)

	health.current_hp = 40
	await _touch(player, pickup)
	_check("hurt: taken, 40 -> 65 HP", pickup.call(&"is_taken") and health.current_hp == 65)
	await _leave(player)

	var capped := _spawn_pickup(HEAL_PICKUP, Vector3(-5, 0, -5))
	await _frames(2)
	health.current_hp = health.max_hp - 10
	await _touch(player, capped)
	_check("heal never goes above max HP", capped.call(&"is_taken") and health.current_hp == health.max_hp)
	await _leave(player)

	var for_dead := _spawn_pickup(HEAL_PICKUP, Vector3(0, 0, -8))
	await _frames(2)
	health.kill()
	await _touch(player, for_dead)
	_check("dead player: not taken", not for_dead.call(&"is_taken") and health.is_dead())


## Every pickup marker in y's regions has the right pickup at the same transform.
func _region_scenes() -> void:
	for path: String in REGIONS:
		var scene: Node = (load(path) as PackedScene).instantiate()
		var markers: Node = scene.get_node(^"Markers")
		var pickups: Node = scene.get_node_or_null(^"Pickups")
		var counts := [0, 0]
		var all_on_marker := pickups != null
		if pickups:
			for child in pickups.get_children():
				var is_xp := _has_script(child, XP_SCRIPT)
				counts[0 if is_xp else 1] += 1
				var marker_name := String(child.name).replace("XpPickup", "PickupXP") \
					.replace("HealPickup", "PickupHeal")
				var marker := markers.get_node_or_null(NodePath(marker_name)) as Node3D
				if marker == null or not (child as Node3D).transform.is_equal_approx(marker.transform):
					all_on_marker = false
		var file := path.get_file()
		_check("%s: %d XP + %d heal pickups" % [file, REGIONS[path][0], REGIONS[path][1]],
			counts == REGIONS[path])
		_check("%s: each pickup sits on its marker" % file, all_on_marker)
		scene.free()
