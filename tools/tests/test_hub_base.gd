extends SceneTree
## Headless test for the Hub base dressing (x 19 Dec 2026): HubBase builds its floor seams,
## glowing rings, channels, holo ring, camp core and console screens; the holo ring turns; the
## solid props (dais, column, racks, consoles, fire pit, junk) leave the spots that matter free:
## player start, Guide, Helper, the Core gate, every exit, the Helper-Guide walk and the open
## middle that the test scenes use as their arena.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_hub_base.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

const EXPECTED_CHECKS := 9

var failures := 0
var checks := 0
var hub: Node3D


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	hub = load("res://world/regions/hub.tscn").instantiate()
	root.add_child(hub)
	for i in 30:
		await physics_frame
	var dressing = hub.get_node(^"Dressing")
	var built: Array = dressing.get_children(true)
	_check("dressing built: seams, rings, channels, slots, holo, lights, 3 screens (%d parts)"
		% built.size(), built.size() >= 11 and dressing.seam_count() > 20)
	var angle: float = dressing._holo.rotation.y
	for i in 10:
		await process_frame
	_check("the holo ring turns", not is_equal_approx(dressing._holo.rotation.y, angle))
	var solids := 0
	for node in hub.get_node(^"Geometry/Walls").get_children():
		if node.name != &"RingWall":
			solids += 1
	_check("solid props sit in Geometry (walk map and collision see them): %d" % solids,
		solids >= 20 and hub.has_node(^"Geometry/Platforms/Dais"))
	var spots: Array[Vector3] = []
	for marker in ["PlayerStart", "GuideSpot", "HelperSpot", "CoreGate"]:
		spots.append((hub.get_node("Markers/" + marker) as Node3D).global_position)
	_check("start, Guide, Helper and Core gate spots are free", _all_free(spots))
	var exits: Array[Vector3] = []
	for a in [0.0, 90.0, 180.0, 270.0]:
		for r in [10.0, 12.5, 14.5]:
			exits.append(HubBase.on_ring(r, a))
	_check("every exit is free from 10 m to the wall", _all_free(exits))
	var walk: Array[Vector3] = []
	for x in range(-5, 6):
		walk.append(Vector3(x, 0.0, -5.0))
	_check("the Helper-Guide line is free", _all_free(walk))
	var arena: Array[Vector3] = []
	for x in range(-5, 6):
		for z in range(-5, 7):
			arena.append(Vector3(x, 0.0, z))
	_check("the middle stays open (test scenes fight there): 11 x 12 m free", _all_free(arena))
	var props: Array[Vector3] = [dressing.shrine_position, Vector3(-10.0, 0.0, -6.0),
		HubBase.on_ring(13.95, 37.0), HubBase.on_ring(13.75, 153.0)]
	var tops: Array[float] = []
	for p in props:
		tops.append(_top(p))
	_check("props stand solid: column, fire pit, rack, console (tops %s)" % [tops],
		tops[0] > 3.5 and tops[1] > 0.3 and tops[2] > 2.0 and tops[3] > 0.9
		and is_equal_approx(_top(dressing.shrine_position + Vector3(1.5, 0.0, 0.0)), 0.3))
	_check("all %d checks ran (got %d)" % [EXPECTED_CHECKS, checks + 1], checks + 1 == EXPECTED_CHECKS)
	print("RESULT: ", "OK" if failures == 0 else "%d FAILED" % failures)
	quit(1 if failures > 0 else 0)


## Height of the first solid surface straight down at p.
func _top(p: Vector3) -> float:
	var space := hub.get_world_3d().direct_space_state
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 10.0, p + Vector3.DOWN))
	return hit.position.y if hit else -1.0


## True when a player-sized capsule standing at each point touches no prop and the floor under
## it is no higher than the dais top (shape queries miss a capsule wholly inside a prop, so the
## ray down checks that too).
func _all_free(points: Array[Vector3]) -> bool:
	var space := hub.get_world_3d().direct_space_state
	var shape := CapsuleShape3D.new()
	shape.radius = 0.4
	shape.height = 1.6
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = 1
	for p in points:
		query.transform = Transform3D(Basis(), p + Vector3(0.0, 1.0, 0.0))
		if not space.intersect_shape(query, 1).is_empty() or _top(p) > 0.31:
			print("  blocked at ", p)
			return false
	return true


func _check(label: String, ok: bool) -> void:
	checks += 1
	if not ok:
		failures += 1
	print(("PASS  " if ok else "FAIL  ") + label)
