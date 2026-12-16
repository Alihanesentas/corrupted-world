extends SceneTree
## Bakes the enemy walk map (task 1.10) from world.tscn and builds world_navigation.tscn.
## Run from the repo root (see world/navigation/README.md):
##   "$GODOT" --headless --path . --script world/navigation/bake_navmesh.gd
## 1. Main map: every door is closed by a blocker, so the main navmesh has a gap at each door.
## 2. Door pieces: a second bake with no blockers, cut to each door's box. The piece fills that gap.
## 3. Scene: Main region + one region per piece under Doors, all disabled (closed) at start.

## Loaded at run time, not preloaded: the world holds Interactables, whose script needs
## the Events autoload.
const WORLD_PATH := "res://world/world.tscn"
const SETTINGS := preload("res://world/navigation/nav_settings.tres")
const NAV_SCRIPT := preload("res://world/navigation/world_navigation.gd")
const OUT_DIR := "res://world/navigation/"

## Blocker height over the door marker; doors are 2.5 m high.
const DOOR_HEIGHT := 2.5
## Door pieces are small, keep them even though they look like islands while cut out.
const DOOR_REGION_MIN_SIZE := 2.0
## Space baked around a door piece so its cut edges are not shrunk by the agent radius.
const DOOR_BORDER := 1.0

## One piece per door. name: node name under Doors (= door name). markers: door marker(s) in world.tscn.
## size: blocker footprint on the ground (x, z) centred on the marker(s), covers the wall cut.
## doors: only for a piece shared by two doors; it opens when all of them are open.
## The dead link return passage is one piece: its 3 m between the doors would be too small to keep alone.
const DOORS := [
	{"name": &"HubCoreGate", "markers": ["Navigation/Hub/Markers/CoreGate"], "size": Vector2(6.0, 2.5)},
	{"name": &"MemoryHiddenWall", "markers": ["Navigation/Memory/Markers/HiddenWall"], "size": Vector2(1.2, 2.0)},
	{"name": &"NetworkHiddenWall", "markers": ["Navigation/Network/Markers/HiddenWall"], "size": Vector2(2.0, 1.2)},
	{"name": &"StorageHiddenWall", "markers": ["Navigation/Storage/Markers/HiddenWall"], "size": Vector2(2.0, 1.2)},
	{"name": &"StorageVaultDoor", "markers": ["Navigation/Storage/Markers/VaultDoor"], "size": Vector2(1.2, 2.0)},
	{"name": &"CorridorsHiddenExitDoor", "markers": ["Navigation/Corridors/Markers/HiddenExitDoor"], "size": Vector2(1.2, 2.0)},
	{"name": &"QuarantineShortcutDoor", "markers": ["Navigation/Quarantine/Markers/ShortcutDoor"], "size": Vector2(2.0, 1.2)},
	{"name": &"RecycleBinCorridorExitDoor", "markers": ["Navigation/RecycleBin/Markers/CorridorExitDoor"], "size": Vector2(1.2, 2.0)},
	{"name": &"DeadLinkReturnPassage", "doors": [&"NetworkHiddenExitDoor", &"DeadLinkCorridorExitDoor"],
		"markers": ["Navigation/Network/Markers/HiddenExitDoor", "Navigation/DeadLink/Markers/CorridorExitDoor"],
		"size": Vector2(2.0, 4.7)},
]


## Middle of a piece: its marker, or the point between its two markers.
static func door_center(door: Dictionary, world: Node3D) -> Vector3:
	var c := Vector3.ZERO
	for path: String in door.markers:
		c += (world.get_node(path) as Node3D).global_position
	return c / door.markers.size()


## True when enemies walk through the piece along x (the passage runs east-west).
static func passage_along_x(door: Dictionary, world: Node3D) -> bool:
	if door.markers.size() > 1:
		var a := (world.get_node(door.markers[0]) as Node3D).global_position
		var b := (world.get_node(door.markers[1]) as Node3D).global_position
		return absf(b.x - a.x) > absf(b.z - a.z)
	return door.size.x < door.size.y


## Door names that must all be open for this piece to open.
static func door_names(door: Dictionary) -> Array:
	return door.get("doors", [door.name])


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var world := (load(WORLD_PATH) as PackedScene).instantiate() as Node3D
	root.add_child(world)
	# CSG builds its shapes a frame later.
	await process_frame
	await physics_frame
	# Sliding walls and door panels (7.1) are left out: the door pieces stand for their gaps.
	for body: Node in get_nodes_in_group(&"door_barrier"):
		(body as CollisionObject3D).collision_layer = 0
	var t0 := Time.get_ticks_msec()

	# 1. Main map with every door blocked.
	var main := SETTINGS.duplicate() as NavigationMesh
	var blocked := _parse(main, world)
	for door: Dictionary in DOORS:
		var center := door_center(door, world)
		var half: Vector2 = door.size / 2.0
		var corners := PackedVector3Array([
			center + Vector3(-half.x, 0.0, -half.y), center + Vector3(half.x, 0.0, -half.y),
			center + Vector3(half.x, 0.0, half.y), center + Vector3(-half.x, 0.0, half.y),
		])
		# carve = false: the blocker is widened by the agent radius like a wall.
		blocked.add_projected_obstruction(corners, center.y - 0.1, DOOR_HEIGHT, false)
	NavigationServer3D.bake_from_source_geometry_data(main, blocked)
	_save(main, "world_navmesh.res")
	print("main: %d polygons" % main.get_polygon_count())

	# 2. One piece per door, from the unblocked map, cut to the door box + agent radius.
	var pieces: Array[NavigationMesh] = []
	for door: Dictionary in DOORS:
		var piece := SETTINGS.duplicate() as NavigationMesh
		piece.region_min_size = DOOR_REGION_MIN_SIZE
		piece.border_size = DOOR_BORDER
		var center := door_center(door, world)
		var size: Vector2 = door.size
		# Grow along the passage by the radius the main map lost around the blocker.
		if passage_along_x(door, world):
			size.x += 2.0 * piece.agent_radius
		else:
			size.y += 2.0 * piece.agent_radius
		# The border is taken from inside the box, so the box grows by the border on every side.
		size += Vector2(2.0 * DOOR_BORDER, 2.0 * DOOR_BORDER)
		piece.filter_baking_aabb = AABB(center + Vector3(-size.x / 2.0, -1.0, -size.y / 2.0), Vector3(size.x, DOOR_HEIGHT + 1.0, size.y))
		NavigationServer3D.bake_from_source_geometry_data(piece, _parse(piece, world))
		_save(piece, "doors/%s.res" % door.name)
		print("door %s: %d polygons" % [door.name, piece.get_polygon_count()])
		pieces.append(piece)

	# 3. The scene enemies and tests use.
	_save_scene(main, pieces)
	print("baked in %.1f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
	quit(0)


func _parse(nav: NavigationMesh, world: Node3D) -> NavigationMeshSourceGeometryData3D:
	var data := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nav, data, world)
	return data


func _save(res: Resource, file: String) -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR + file.get_base_dir())
	var err := ResourceSaver.save(res, OUT_DIR + file)
	if err != OK:
		push_error("Could not save %s (%d)" % [file, err])
		quit(1)
	res.take_over_path(OUT_DIR + file)


func _save_scene(main: NavigationMesh, pieces: Array[NavigationMesh]) -> void:
	var nav := Node3D.new()
	nav.name = &"WorldNavigation"
	nav.set_script(NAV_SCRIPT)
	var main_region := NavigationRegion3D.new()
	main_region.name = &"Main"
	main_region.navigation_mesh = main
	nav.add_child(main_region)
	main_region.owner = nav
	var doors := Node3D.new()
	doors.name = &"Doors"
	nav.add_child(doors)
	doors.owner = nav
	for i in DOORS.size():
		var region := NavigationRegion3D.new()
		region.name = DOORS[i].name
		region.navigation_mesh = pieces[i]
		region.enabled = false
		# Which doors open this piece; world_navigation.gd reads it.
		region.set_meta(&"doors", door_names(DOORS[i]))
		doors.add_child(region)
		region.owner = nav
	var scene := PackedScene.new()
	scene.pack(nav)
	_save(scene, "world_navigation.tscn")
	nav.free()
