extends SceneTree
## Headless test for the Hub's computer-part dressing (y 23 Dec 2026, HubTechProps, HubLedPosts):
## the fire pit and its amber lamp are gone and the Storage path is open; the server column keeps
## its shape and normal look but draws with its own bright, outlined ASCII style (F2); racks,
## heat sinks, boards, chips and capacitors are built and every part has an ASCII style; the
## every exit mouth is clear across its width (Patch5 stood in the west one); the LED posts
## stand at the wall's foot, 3 m or more from any exit, solid; the walk map reaches Storage.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_hub_visuals.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

const EXPECTED_CHECKS := 11
const HUB := "res://world/regions/hub.tscn"
const WORLD := "res://world/world.tscn"
const NAV := "res://world/navigation/world_navigation.tscn"
const ASCII_MAP := preload("res://rendering/ascii/ascii_materials.tres")
const CHIP_BODY := preload("res://world/props/materials/chip_body.tres")
const HUB_PANEL := preload("res://world/props/materials/hub_panel.tres")
const TOWER := preload("res://world/props/materials/hub/hub_tower.tres")
const TOWER_CAP := preload("res://world/props/materials/hub/hub_tower_cap.tres")
const COPPER := preload("res://world/props/materials/hub/hub_copper.tres")
## Old fire pit centre and the Storage expert's spot (end of the walk).
const PIT := Vector3(-10.0, 0.0, -6.0)
const STORAGE_SPOT := Vector3(-45.0, 0.0, 3.5)

var failures := 0
var checks := 0
var hub: Node3D


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	hub = (load(HUB) as PackedScene).instantiate() as Node3D
	root.add_child(hub)
	for i in 30:
		await physics_frame
	_test_pit_gone()
	_test_tower()
	_test_props()
	_test_posts()
	hub.queue_free()
	await process_frame
	await _test_walk_map()
	_check("all %d checks ran (got %d)" % [EXPECTED_CHECKS, checks + 1], checks + 1 == EXPECTED_CHECKS)
	print("RESULT: ", "OK" if failures == 0 else "%d FAILED" % failures)
	quit(1 if failures > 0 else 0)


func _test_pit_gone() -> void:
	var warm: Array[String] = []
	for light in _all(hub, &"OmniLight3D"):
		var c: Color = (light as OmniLight3D).light_color
		if c.r - c.b > 0.3:
			warm.append(String(light.name))
	_check("fire pit, its core and amber lamp are gone (warm lights: %s)" % [warm],
		not hub.has_node(^"Geometry/Walls/FirePit") and not "pit_position" in hub.get_node(^"Dressing")
		and warm.is_empty() and _top(PIT) < 0.1)
	var path: Array[Vector3] = []
	for i in 26:
		for z in [-1.0, 0.0, 1.0]:
			path.append(Vector3(-2.0 - 0.5 * i, 0.0, z))
	_check("the path to Storage is open from the middle to the west exit", _all_free(path))
	var mouths: Array[Vector3] = []
	for angle in [0.0, 90.0, 180.0, 270.0]:
		var side := HubBase.on_ring(1.0, angle + 90.0)
		for r in [12.5, 14.0, 15.5]:
			for lateral in [-2.2, -1.1, 0.0, 1.1, 2.2]:
				mouths.append(HubBase.on_ring(r, angle) + side * lateral)
	_check("every exit mouth is clear across its width (Patch5 gone)",
		not hub.has_node(^"Geometry/Walls/Patch5") and _all_free(mouths))


func _test_tower() -> void:
	var column := hub.get_node(^"Geometry/Walls/ServerColumn") as CSGBox3D
	var cap := hub.get_node(^"Geometry/Walls/ColumnCap") as CSGBox3D
	var same_look := TOWER.albedo_color == CHIP_BODY.albedo_color and TOWER.roughness == CHIP_BODY.roughness \
		and TOWER_CAP.shader == HUB_PANEL.shader \
		and TOWER_CAP.get_shader_parameter(&"albedo_color") == HUB_PANEL.get_shader_parameter(&"albedo_color")
	_check("tower keeps its shape, place and normal look (own copies of its materials)",
		column.material == TOWER and cap.material == TOWER_CAP and same_look
		and column.size == Vector3(1.3, 3.4, 1.3) and cap.size == Vector3(1.6, 0.2, 1.6)
		and column.position.is_equal_approx(Vector3(8.66025, 2.0, 5.0)))
	var style: AsciiStyle = ASCII_MAP.styles.get(TOWER)
	var old: AsciiStyle = ASCII_MAP.styles.get(CHIP_BODY)
	_check("F2: tower and cap share a bright, outlined style above the old chip style",
		style != null and ASCII_MAP.styles.get(TOWER_CAP) == style and style.outline
		and style.brightness >= 1.5 and old != null and style.brightness > old.brightness)


func _test_props() -> void:
	var tech := hub.get_node(^"TechProps") as HubTechProps
	var counts: Dictionary = tech.counts
	_check("computer parts built: %s" % [counts],
		counts.get(&"racks") == 4 and counts.get(&"heatsinks") == 8 and counts.get(&"boards") == 4
		and counts.get(&"chips") == 3 and counts.get(&"capacitors") == 3)
	var materials: Array[Material] = []
	var walls := hub.get_node(^"Geometry/Walls")
	for id in ["Rack1", "Rib1", "Patch1", "Junk1", "Junk2"]:
		materials.append((walls.get_node(id) as CSGBox3D).material)
	for part in tech.parts:
		materials.append(part.material_override)
	for mesh in _all(hub.get_node(^"LedPosts"), &"MeshInstance3D"):
		materials.append((mesh as MeshInstance3D).material_override)
	var unstyled: Array[String] = []
	var pink: Array[String] = []
	for m in materials:
		if not ASCII_MAP.styles.has(m):
			unstyled.append(m.resource_path.get_file())
		var albedo: Color = m.get(&"albedo_color")
		if m != COPPER and albedo.r - albedo.b > 0.15:
			pink.append(m.resource_path.get_file())
	_check("F2: every part material has an ASCII style (missing: %s)" % [unstyled], unstyled.is_empty())
	_check("no pink or orange left on the props (copper traces aside): %s" % [pink], pink.is_empty())


func _test_posts() -> void:
	var posts := hub.get_node(^"LedPosts") as HubLedPosts
	var ok := posts.post_count() == posts.spots.size() and posts.spots.size() >= 2
	for spot in posts.spots:
		var r := Vector2(spot.x, spot.z).length()
		ok = ok and r >= 13.5 and _top(spot) > 2.0 and _exit_gap(spot) >= 3.0
	_check("LED posts stand solid at the wall's foot, 3 m or more from every exit", ok)


func _test_walk_map() -> void:
	var world := (load(WORLD) as PackedScene).instantiate() as Node3D
	root.add_child(world)
	var nav := (load(NAV) as PackedScene).instantiate() as Node3D
	root.add_child(nav)
	var map := (nav.get_node("Main") as NavigationRegion3D).get_navigation_map()
	var it := NavigationServer3D.map_get_iteration_id(map)
	var frames := 0
	while NavigationServer3D.map_get_iteration_id(map) == it and frames < 600:
		await physics_frame
		frames += 1
	for i in 30:
		await physics_frame
	var start := (world.get_node("Navigation/Hub/Markers/PlayerStart") as Node3D).global_position
	var goal := NavigationServer3D.map_get_closest_point(map, STORAGE_SPOT)
	var path := NavigationServer3D.map_get_path(map, start, goal, true)
	var reached := goal.distance_to(STORAGE_SPOT) < 1.0 and not path.is_empty() \
		and path[path.size() - 1].distance_to(goal) < 0.3
	var pit_open := NavigationServer3D.map_get_closest_point(map, PIT).distance_to(PIT) < 0.3
	var posts_cut := true
	for spot in (world.get_node("Navigation/Hub/LedPosts") as HubLedPosts).spots:
		posts_cut = posts_cut and NavigationServer3D.map_get_closest_point(map, spot).distance_to(spot) > 0.4
	_check("walk map rebaked: reaches Storage, old pit spot walkable, posts cut out (%s %s %s)"
		% [reached, pit_open, posts_cut], reached and pit_open and posts_cut)
	world.queue_free()
	nav.queue_free()
	await process_frame


## Distance along the floor from p to the nearest exit's edge (exits are 6 m wide).
func _exit_gap(p: Vector3) -> float:
	var gap := INF
	for angle in [0.0, 90.0, 180.0, 270.0]:
		var axis := HubBase.on_ring(1.0, angle)
		var side := HubBase.on_ring(1.0, angle + 90.0)
		for edge in [-3.0, 3.0]:
			var corner := axis * 15.0 + side * edge
			gap = minf(gap, Vector2(p.x - corner.x, p.z - corner.z).length())
	return gap


## Every node of a class under `from`, internal children included.
func _all(from: Node, class_id: StringName) -> Array[Node]:
	var found: Array[Node] = []
	for child in from.get_children(true):
		if child.is_class(class_id):
			found.append(child)
		found.append_array(_all(child, class_id))
	return found


## Height of the first solid surface straight down at p.
func _top(p: Vector3) -> float:
	var space := hub.get_world_3d().direct_space_state
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 10.0, p + Vector3.DOWN))
	return hit.position.y if hit else -1.0


## True when a player-sized capsule at each point touches nothing solid and stands on the floor.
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
		if not space.intersect_shape(query, 1).is_empty() or _top(p) > 0.1:
			print("  blocked at ", p)
			return false
	return true


func _check(label: String, ok: bool) -> void:
	checks += 1
	if not ok:
		failures += 1
	print(("PASS  " if ok else "FAIL  ") + label)
