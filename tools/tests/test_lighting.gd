extends SceneTree
## Headless test for the game's lighting (1.8, x 17 Dec 2026) on the real world: the world's
## greybox light and environment are replaced (one WorldEnvironment left); only the sun casts
## shadows, orthogonal, 40 m; each region light hangs over its region, starts rust red and
## flickers; a repair fades it to the region's calm colour and stops the flicker, other
## regions stay broken; the Core calms when the Virus dies; the objective beam follows
## Events.objective_changed and hides with no goal; a region repaired before load starts calm.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_lighting.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

const EXPECTED_CHECKS := 20

## Loaded at run time: the lighting scripts name autoloads (Events, RegionState).
var failures := 0
var checks := 0
var events: Node
var region_state: Node


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	events = root.get_node("Events")
	region_state = root.get_node("RegionState")
	region_state.reset()
	var world: Node3D = load("res://world/world.tscn").instantiate()
	root.add_child(world)
	var lighting: Node3D = load("res://world/lighting/world_lighting.tscn").instantiate()
	lighting.world = world
	root.add_child(lighting)
	await _frames(2)

	print("-- environment and sun")
	_check("greybox environment removed", world.get_node_or_null(^"GreyboxPreview/WorldEnvironment") == null)
	_check("greybox sun removed", world.get_node_or_null(^"GreyboxPreview/Sun") == null)
	_check("one WorldEnvironment in the tree", _count(root, "WorldEnvironment") == 1)
	var sun := lighting.get_node(^"Sun") as DirectionalLight3D
	_check("sun casts orthogonal shadows to 40 m", sun.shadow_enabled
		and sun.directional_shadow_mode == DirectionalLight3D.SHADOW_ORTHOGONAL
		and is_equal_approx(sun.directional_shadow_max_distance, 40.0))
	var others_cast := false
	for light in _all(lighting, "Light3D"):
		if light != sun and (light as Light3D).shadow_enabled:
			others_cast = true
	_check("no other light casts shadows", not others_cast)

	print("-- region lights")
	var memory := lighting.get_node(^"Regions/Memory") as OmniLight3D
	var network := lighting.get_node(^"Regions/Network") as OmniLight3D
	var core := lighting.get_node(^"Regions/Core") as OmniLight3D
	var memory_region := world.get_node(^"Navigation/Memory") as Node3D
	_check("memory light over its region", memory.global_position.is_equal_approx(
		memory_region.global_position + Vector3.UP * memory.get("height")))
	_check("starts broken rust red", not memory.get("repaired") and memory.light_color.r > memory.light_color.g * 2.0)
	# Sample by time, not by frame count: headless frames can be a few ms, and one flicker
	# level may hold up to flicker_max_hold (0.35 s), so 1.5 s always spans at least 4 jumps.
	var energies := {}
	var until := Time.get_ticks_msec() + 1500
	while Time.get_ticks_msec() < until:
		await process_frame
		energies[snappedf(memory.light_energy, 0.001)] = true
	_check("broken light flickers", energies.size() > 2)

	events.region_repaired.emit(&"memory")
	await process_frame
	_check("repair starts the fade (not instant)", memory.get("repaired") and not memory.light_color.is_equal_approx(memory.get("calm_color")))
	await create_timer(float(memory.get("fade_seconds")) + 0.2).timeout
	_check("after the fade: calm colour", memory.light_color.is_equal_approx(memory.get("calm_color")))
	_check("after the fade: calm energy", is_equal_approx(memory.light_energy, memory.get("calm_energy")))
	var steady := memory.light_energy
	await _frames(10)
	_check("repaired light no longer flickers", is_equal_approx(memory.light_energy, steady))
	_check("other regions stay broken", not network.get("repaired"))
	_check("core waits for the boss", not core.get("repaired"))
	events.boss_defeated.emit()
	await process_frame
	_check("boss death calms the core", core.get("repaired"))

	print("-- objective beam")
	var beam := lighting.get_node(^"ObjectiveBeam") as Node3D
	_check("beam hidden with no goal yet", not beam.visible)
	var target := Node3D.new()
	root.add_child(target)
	target.global_position = Vector3(12, 0, -40)
	events.objective_changed.emit(&"memory", "Repair MEMORY", target)
	await _frames(2)
	_check("beam stands on the goal", beam.visible and beam.global_position.is_equal_approx(target.global_position))
	events.objective_changed.emit(&"", "", null)
	await process_frame
	_check("no goal hides the beam", not beam.visible)

	print("-- region already repaired when the scene loads")
	lighting.queue_free()
	world.queue_free()
	await process_frame
	region_state.reset()
	events.region_repaired.emit(&"network")
	world = load("res://world/world.tscn").instantiate()
	root.add_child(world)
	lighting = load("res://world/lighting/world_lighting.tscn").instantiate()
	lighting.world = world
	root.add_child(lighting)
	await _frames(2)
	var reloaded := lighting.get_node(^"Regions/Network") as OmniLight3D
	_check("repaired network loads calm", reloaded.get("repaired")
		and reloaded.light_color.is_equal_approx(reloaded.get("calm_color")))

	_check("all %d checks ran" % EXPECTED_CHECKS, checks + 1 == EXPECTED_CHECKS)
	region_state.reset()
	print("RESULT: %s" % ("OK" if failures == 0 else "%d FAILED" % failures))
	quit(1 if failures else 0)


func _count(node: Node, type: String) -> int:
	return _all(node, type).size()


func _all(node: Node, type: String) -> Array[Node]:
	var found: Array[Node] = []
	if node.is_class(type):
		found.append(node)
	for child in node.get_children():
		found.append_array(_all(child, type))
	return found


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _check(label: String, ok: bool) -> void:
	checks += 1
	if ok:
		print("PASS ", label)
	else:
		failures += 1
		print("FAIL ", label)
