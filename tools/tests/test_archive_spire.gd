extends SceneTree
## Headless test for Storage's landmark (1.7): the archive spire's platters wobble
## while the region is broken, ignore other regions' repairs, run true after
## Storage is repaired, and the read arm moves. The spire stands on its marker.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_archive_spire.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

## Loaded at run time and kept untyped: the spire script names the Events
## autoload, which does not exist yet when this script is compiled.

var failures := 0


func _init() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		failures += 1


func _frames(n: int) -> void:
	for i in n:
		await process_frame


## Largest platter tilt (x or z rotation) seen over a few frames, in degrees.
func _max_tilt(spire: Node, frames: int) -> float:
	var most := 0.0
	for f in frames:
		await process_frame
		for platter: Node3D in spire.get_node("Platters").get_children():
			most = maxf(most, maxf(absf(platter.rotation.x), absf(platter.rotation.z)))
	return rad_to_deg(most)


func _run() -> void:
	var events: Node = root.get_node("Events")
	var spire: Node3D = load("res://world/props/archive_spire.tscn").instantiate()
	spire.settle_seconds = 0.2
	root.add_child(spire)
	var broken := await _max_tilt(spire, 40)
	_check("platters wobble while broken (%.1f deg)" % broken, broken > 3.0)
	var arm: Node3D = spire.get_node("Arm")
	var arm_start := arm.rotation.y
	# Seeks are timed in seconds; headless frames are short, so wait real time.
	await create_timer(spire.arm_seek_seconds * 1.6).timeout
	_check("read arm seeks", absf(arm.rotation.y - arm_start) > 0.01)
	events.region_repaired.emit(&"memory")
	await _frames(30)
	var other := await _max_tilt(spire, 30)
	_check("another region's repair changes nothing (%.1f deg)" % other, other > 3.0)
	events.region_repaired.emit(&"storage")
	await _frames(40)
	var calm := await _max_tilt(spire, 20)
	_check("platters run true after Storage is repaired (%.2f deg)" % calm, calm < 0.05)
	spire.queue_free()

	var storage: Node3D = load("res://world/regions/storage.tscn").instantiate()
	root.add_child(storage)
	var placed: Node3D = storage.get_node("Dress/ArchiveSpire")
	var marker: Node3D = storage.get_node("Markers/LandmarkTower")
	_check("spire stands on the landmark marker", placed.position.is_equal_approx(marker.position))
	var body: StaticBody3D = placed.get_node("Body")
	_check("spire body is solid on layer 1", body.collision_layer == 1 and body.get_child_count() == 3)
	storage.queue_free()
	print("FAILURES: %d" % failures)
	quit(1 if failures > 0 else 0)
