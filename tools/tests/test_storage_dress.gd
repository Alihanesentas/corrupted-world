extends SceneTree
## Headless test for the last Storage dressing (1.7, x 17 Dec 2026): the disk-cover frame
## stands on the vault door, the faint file run ends inside the hidden wall's gap, the
## clutter keeps away from shelf rows, spawn markers and the vault room, and none of it adds
## collision (the baked NavMesh stays valid).
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_storage_dress.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

const EXPECTED_CHECKS := 12
## Clutter must keep at least this far from a shelf row's box and from a marker, in metres.
const ROW_CLEARANCE := 1.0
const MARKER_CLEARANCE := 1.3

var failures := 0
var checks := 0


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var storage: Node3D = load("res://world/regions/storage.tscn").instantiate()
	root.add_child(storage)
	await process_frame
	var frame := storage.get_node_or_null(^"Dress/VaultFrame") as Node3D
	var hint := storage.get_node_or_null(^"Dress/HiddenWallHint") as Node3D
	var clutter := storage.get_node_or_null(^"Dress/Clutter") as Node3D
	_check("frame, hint and clutter exist", frame != null and hint != null and clutter != null)

	print("-- no collision")
	var bodies := 0
	for part in [frame, hint, clutter]:
		bodies += part.find_children("*", "CollisionObject3D", true, false).size()
	_check("none of it adds a collision body", bodies == 0)

	print("-- vault frame")
	var door := storage.get_node(^"Markers/VaultDoor") as Node3D
	_check("frame stands on the vault door", frame.position.is_equal_approx(door.position))
	var north := frame.get_node(^"JambNorth") as Node3D
	var south := frame.get_node(^"JambSouth") as Node3D
	_check("jambs leave the 2 m door gap free", absf(north.position.z) - 0.175 >= 0.999
		and absf(south.position.z) - 0.175 >= 0.999)

	print("-- hidden wall hint")
	var hidden := storage.get_node(^"Markers/HiddenWall") as Node3D
	var dashes := hint.get_children()
	var last := dashes[0] as Node3D
	for dash: Node3D in dashes:
		if dash.position.z > last.position.z:
			last = dash
	var end := hint.position + last.position + Vector3(0, 0, last.scale.z * 0.5)
	_check("run ends at the wall, inside the gap", absf(end.x - hidden.position.x) < 1.0
		and absf(end.z - (hidden.position.z - 0.25)) < 0.1)
	var shrinking := true
	var by_z := dashes.duplicate()
	by_z.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.position.z > b.position.z)
	for i in range(1, by_z.size()):
		if by_z[i].scale.z >= by_z[i - 1].scale.z:
			shrinking = false
	_check("dashes fade out away from the wall", shrinking and by_z.size() >= 5)
	var hint_mat := (last as MeshInstance3D).get_active_material(0) as StandardMaterial3D
	var sector_on := load("res://world/props/materials/sector_on.tres") as StandardMaterial3D
	var amber := load("res://world/props/materials/glow_amber.tres") as StandardMaterial3D
	_check("hint glows between a lit sector and amber", hint_mat.emission_energy_multiplier > sector_on.emission_energy_multiplier
		and hint_mat.emission_energy_multiplier < amber.emission_energy_multiplier)

	print("-- clutter")
	var rows := _row_boxes(storage)
	var markers := storage.get_node(^"Markers").get_children()
	var near_row := []
	var near_marker := []
	var in_vault := []
	var pieces := clutter.get_children()
	for piece: Node3D in pieces:
		var p := piece.position
		for box: AABB in rows:
			if _flat_distance(box, p) < ROW_CLEARANCE:
				near_row.append(piece.name)
		for marker: Node3D in markers:
			if marker.name != &"LandmarkTower" and Vector2(p.x - marker.position.x, p.z - marker.position.z).length() < MARKER_CLEARANCE:
				near_marker.append(piece.name)
		if p.x < -8.74 and p.z < -8.74:
			in_vault.append(piece.name)
	_check("at least 12 pieces of clutter", pieces.size() >= 12)
	_check("clutter clear of shelf rows %s" % [near_row], near_row.is_empty())
	_check("clutter clear of markers %s" % [near_marker], near_marker.is_empty())
	_check("clutter out of the vault room %s" % [in_vault], in_vault.is_empty())

	_check("all %d checks ran" % EXPECTED_CHECKS, checks + 1 == EXPECTED_CHECKS)
	print("RESULT: %s" % ("OK" if failures == 0 else "%d FAILED" % failures))
	quit(1 if failures else 0)


## Floor footprints of the maze shelf rows (Dress/ShelfColliders), in region space.
func _row_boxes(storage: Node3D) -> Array[AABB]:
	var boxes: Array[AABB] = []
	for shape: CollisionShape3D in storage.get_node(^"Dress/ShelfColliders").get_children():
		var size := (shape.shape as BoxShape3D).size
		boxes.append(AABB(shape.position - size * 0.5, size))
	return boxes


func _flat_distance(box: AABB, p: Vector3) -> float:
	var dx := maxf(maxf(box.position.x - p.x, 0.0), p.x - box.end.x)
	var dz := maxf(maxf(box.position.z - p.z, 0.0), p.z - box.end.z)
	return Vector2(dx, dz).length()


func _check(label: String, ok: bool) -> void:
	checks += 1
	if ok:
		print("PASS ", label)
	else:
		failures += 1
		print("FAIL ", label)
