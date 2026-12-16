extends SceneTree
## Headless test for Storage dressing (1.7): ShelfRows fills its rows with shelf racks,
## draws them as a few MultiMeshes with Storage materials, and the region keeps solid
## colliders on layer 1 where the old maze walls stood (the baked NavMesh depends on it).
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_shelf_rows.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

var failures := 0


func _init() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		failures += 1


func _run() -> void:
	_test_row_filling()
	await _test_storage_scene()
	print("FAILURES: %d" % failures)
	quit(1 if failures > 0 else 0)


func _test_row_filling() -> void:
	var rows := ShelfRows.new()
	rows.prop_length = 2.0
	rows.min_gap = 0.12
	rows.rows = [Vector4(0, 0, 6.63, 0)] as Array[Vector4]
	var places := rows.prop_transforms()
	_check("a 6.63 m row holds 3 racks", places.size() == 3)
	var gap := places[1].origin.x - places[0].origin.x - 2.0
	_check("racks share the spare length (gap %.2f m)" % gap, gap >= 0.12 and gap < 0.3)
	_check("every other rack is turned around", places[1].basis.x.dot(places[0].basis.x) < -0.99)
	rows.rows = [Vector4(0, 0, 0, 5.83)] as Array[Vector4]
	places = rows.prop_transforms()
	_check("a row along z turns the racks along z", absf(places[0].basis.x.z) > 0.99)
	_check("a 5.83 m row holds 2 racks", places.size() == 2)
	rows.free()


func _test_storage_scene() -> void:
	var storage: Node3D = load("res://world/regions/storage.tscn").instantiate()
	root.add_child(storage)
	await process_frame
	var shelves: ShelfRows = storage.get_node("Dress/Shelves")
	var racks := shelves.prop_transforms().size()
	_check("Storage maze has %d racks (expect 55-80)" % racks, racks >= 55 and racks <= 80)
	var drawn := shelves.get_children(true).filter(func(n: Node) -> bool: return n is MultiMeshInstance3D)
	_check("racks drawn by %d MultiMeshes (expect <= 16)" % drawn.size(), drawn.size() > 0 and drawn.size() <= 16)
	var materials := drawn.map(func(n: MultiMeshInstance3D) -> String: return n.material_override.resource_name)
	_check("shelf bodies use storage_shelf", materials.has("storage_shelf"))
	_check("prop_body is swapped out", not materials.has("prop_body"))
	_check("no maze CSG walls left", storage.get_node_or_null("Geometry/Walls/MazeWalls") == null)
	var sectors := storage.get_node("Dress/SectorGrid").get_children(true).filter(
		func(n: Node) -> bool: return n is MultiMeshInstance3D and n.multimesh != null)
	var plates: int = sectors.reduce(func(sum: int, n: MultiMeshInstance3D) -> int: return sum + n.multimesh.instance_count, 0)
	_check("sector floor covers the region with 2 m plates (%d)" % plates, plates == 400)
	var body: StaticBody3D = storage.get_node("Dress/ShelfColliders")
	_check("shelf colliders on layer 1", body.collision_layer == 1)
	_check("15 shelf collider rows", body.get_child_count() == 15)
	# A ray across the old wall line at x = -14.57 must still hit something.
	await physics_frame
	var space := storage.get_world_3d().direct_space_state
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(-17, 1, 5), Vector3(-12, 1, 5)))
	_check("old maze wall line still blocks", not hit.is_empty() and absf(hit.position.x + 14.97) < 0.05)
	storage.queue_free()
