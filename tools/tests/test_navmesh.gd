extends SceneTree
## Headless test for the enemy walk map (1.10): no islands, every area reachable from the hub,
## closed doors cut their room off, each door opens its room, and narrow passages stay open.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_navmesh.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

## Loaded at run time, not preloaded: the world holds Interactables, whose script needs
## the Events autoload (architecture.md, tests).
const WORLD_PATH := "res://world/world.tscn"
const NAV := preload("res://world/navigation/world_navigation.tscn")
const BAKE := preload("res://world/navigation/bake_navmesh.gd")

## A path counts as arriving when it ends this close to the target.
const ARRIVE := 0.3
## 2 m doors and gaps lose 2 × 0.4 m to the agent radius (1.2 m left), edge strips and
## 10 cm cells a little more; 3 m paths keep about 2.2 m.
const MIN_DOOR_WIDTH := 1.0
const MIN_PATH_WIDTH := 2.1

var failures := 0
var world: Node3D
var nav: Node3D
var map: RID
var start: Vector3


func _init() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		failures += 1


func _run() -> void:
	world = (load(WORLD_PATH) as PackedScene).instantiate() as Node3D
	root.add_child(world)
	nav = NAV.instantiate() as Node3D
	root.add_child(nav)
	map = (nav.get_node("Main") as NavigationRegion3D).get_navigation_map()
	start = _pos("Navigation/Hub/Markers/PlayerStart")
	await _settle()

	await _test_doors_open()
	await _test_doors_closed()
	await _test_each_entrance()
	_test_set_door_open()
	print("%d failed" % failures)
	quit(1 if failures > 0 else 0)


# --- doors open: whole map -------------------------------------------------------------

func _test_doors_open() -> void:
	await _set_doors([], true)
	var main := (nav.get_node("Main") as NavigationRegion3D).navigation_mesh
	var islands := 0
	for i in main.get_polygon_count():
		if not _reachable(_poly_center(main, i)):
			islands += 1
	_check("doors open: every main polygon reachable from the hub (unreachable %d)" % islands, islands == 0)

	for area: String in ["Hub", "Corridors", "Memory", "Network", "Storage", "Core", "Quarantine", "DeadLink", "RecycleBin"]:
		_check("doors open: %s reachable" % area, _reachable(_pos("Navigation/%s" % area)))
	_check("doors open: Storage vault reachable", _reachable(_vault()))

	# Upper floors: the map must lie on top of them and reach them.
	for top: String in [
		"Network/Dress/StructureColliders/CenterTower", "Network/Dress/StructureColliders/RouterNorth",
		"Network/Dress/StructureColliders/RouterEast", "Network/Dress/StructureColliders/RouterSouth",
		"Network/Geometry/Platforms/ShortcutLedge", "Memory/Geometry/Platforms/TerminalPlatform",
		"Quarantine/Geometry/Platforms/ExitLedge", "DeadLink/Geometry/Platforms/PlatformNW",
		"DeadLink/Geometry/Platforms/PlatformNE", "RecycleBin/Geometry/Platforms/PlatformNW",
		"RecycleBin/Geometry/Platforms/PlatformNE"]:
		var p := _upper_floor_point(_box_top(world.get_node("Navigation/" + top)))
		var on_map := NavigationServer3D.map_get_closest_point(map, p).distance_to(p) < ARRIVE
		_check("upper floor %s on the map and reachable" % top.get_file(), on_map and _reachable(p))

	# Narrow places stay open.
	for door: Dictionary in BAKE.DOORS:
		# Measure across the passage.
		var across := Vector3.BACK if BAKE.passage_along_x(door, world) else Vector3.RIGHT
		var w := _width(BAKE.door_center(door, world), across)
		_check("door %s open width %.2f m >= %.1f" % [door.name, w, MIN_DOOR_WIDTH], w >= MIN_DOOR_WIDTH)
	# DeadLink's server boxes are dressed: their collision lives in Dress/StructureColliders.
	for gap: Array in [["DeadLink", "Dress/StructureColliders", "ServerBoxA", "ServerBoxB"],
			["RecycleBin", "Geometry/Walls", "ServerBox1", "ServerBox2"]]:
		var a := _pos("Navigation/%s/%s/%s" % [gap[0], gap[1], gap[2]])
		var b := _pos("Navigation/%s/%s/%s" % [gap[0], gap[1], gap[3]])
		var mid := Vector3((a.x + b.x) / 2.0, 0.0, (a.z + b.z) / 2.0)
		var w := _width(mid, Vector3.RIGHT)
		_check("%s 2 m gap width %.2f m >= %.1f" % [gap[0], w, MIN_DOOR_WIDTH], w >= MIN_DOOR_WIDTH)
	for path: String in ["Quarantine/Geometry/Floor/EntryFloor", "DeadLink/Geometry/Floor/EntryCorridorFloor"]:
		var p := _pos("Navigation/" + path)
		var w := _width(Vector3(p.x, 0.0, p.z), Vector3.BACK)
		_check("3 m hidden path %s width %.2f m >= %.1f" % [path.get_file(), w, MIN_PATH_WIDTH], w >= MIN_PATH_WIDTH)


# --- doors closed: the game's start state ---------------------------------------------

func _test_doors_closed() -> void:
	await _set_doors([], false)
	for area: String in ["Hub", "Corridors", "Memory", "Network", "Storage"]:
		_check("doors closed: %s reachable" % area, _reachable(_pos("Navigation/%s" % area)))
	for area: String in ["Core", "Quarantine", "DeadLink", "RecycleBin"]:
		_check("doors closed: %s cut off" % area, not _reachable(_pos("Navigation/%s" % area)))
	_check("doors closed: Storage vault cut off", not _reachable(_vault()))


# --- one way in at a time ------------------------------------------------------------

func _test_each_entrance() -> void:
	var cases := [
		[[&"HubCoreGate"], "Core"],
		[[&"StorageVaultDoor"], "vault"],
		[[&"MemoryHiddenWall"], "Quarantine"],
		[[&"QuarantineShortcutDoor"], "Quarantine"],
		[[&"NetworkHiddenWall"], "DeadLink"],
		[[&"DeadLinkReturnPassage"], "DeadLink"],
		[[&"StorageHiddenWall"], "RecycleBin"],
		# The south corridor lies behind the Core gate.
		[[&"HubCoreGate", &"CorridorsHiddenExitDoor", &"RecycleBinCorridorExitDoor"], "RecycleBin"],
	]
	for c: Array in cases:
		await _set_doors(c[0], true)
		var target := _vault() if c[1] == "vault" else _pos("Navigation/%s" % c[1])
		_check("only %s open: %s reachable" % [", ".join(c[0]), c[1]], _reachable(target))
	await _set_doors([], false)


# --- the call stage 7.1 will use ---------------------------------------------------

func _test_set_door_open() -> void:
	var piece := nav.get_node("Doors/DeadLinkReturnPassage") as NavigationRegion3D
	var gate := nav.get_node("Doors/HubCoreGate") as NavigationRegion3D
	nav.set_door_open(&"HubCoreGate", true)
	_check("set_door_open opens a single door", gate.enabled)
	nav.set_door_open(&"HubCoreGate", false)
	_check("set_door_open closes it again", not gate.enabled)
	nav.set_door_open(&"NetworkHiddenExitDoor", true)
	_check("shared passage stays closed with one of its doors open", not piece.enabled)
	nav.set_door_open(&"DeadLinkCorridorExitDoor", true)
	_check("shared passage opens with both doors open", piece.enabled)
	nav.set_door_open(&"NetworkHiddenExitDoor", false)
	_check("shared passage closes when one door closes", not piece.enabled)
	nav.set_door_open(&"DeadLinkCorridorExitDoor", false)


# --- helpers -------------------------------------------------------------------------

## The middle of a platform top, or, if a prop stands there (7.1: the dead link room's upstairs
## router), the first point 1.2 m around it that is on the map.
func _upper_floor_point(middle: Vector3) -> Vector3:
	for offset: Vector3 in [Vector3.ZERO, Vector3(1.2, 0, 0), Vector3(-1.2, 0, 0), Vector3(0, 0, 1.2), Vector3(0, 0, -1.2)]:
		var p := middle + offset
		if NavigationServer3D.map_get_closest_point(map, p).distance_to(p) < ARRIVE:
			return p
	return middle


func _pos(path: String) -> Vector3:
	return (world.get_node(path) as Node3D).global_position


## Middle of a box's top face: a CSG box, or a box collider of a dressed structure.
func _box_top(node: Node) -> Vector3:
	var height: float
	if node is CSGBox3D:
		height = (node as CSGBox3D).size.y
	else:
		height = ((node as CollisionShape3D).shape as BoxShape3D).size.y
	return (node as Node3D).global_position + Vector3(0.0, height / 2.0, 0.0)


## Middle of the vault room, from its two inner walls.
func _vault() -> Vector3:
	var south := _pos("Navigation/Storage/Geometry/Walls/VaultRoom/VaultWallSouth")
	var east := _pos("Navigation/Storage/Geometry/Walls/VaultRoom/VaultWallEast")
	return Vector3(south.x, 0.0, east.z)


func _poly_center(mesh: NavigationMesh, i: int) -> Vector3:
	var c := Vector3.ZERO
	var poly := mesh.get_polygon(i)
	for idx in poly:
		c += mesh.vertices[idx]
	return c / poly.size()


## True when a path from the hub start ends on the map point closest to target.
func _reachable(target: Vector3) -> bool:
	var goal := NavigationServer3D.map_get_closest_point(map, target)
	var path := NavigationServer3D.map_get_path(map, start, goal, true)
	return not path.is_empty() and path[path.size() - 1].distance_to(goal) < ARRIVE


## Width of the map through p along a horizontal axis, sampled every 5 cm.
func _width(p: Vector3, axis: Vector3) -> float:
	var step := 0.05
	var on := func(q: Vector3) -> bool:
		var c := NavigationServer3D.map_get_closest_point(map, q)
		return Vector2(c.x - q.x, c.z - q.z).length() < 0.03 and absf(c.y - q.y) < 0.5
	if not on.call(p):
		return 0.0
	var count := 1
	for dir in [-1.0, 1.0]:
		var d := step
		while d < 5.0 and on.call(p + axis * d * dir):
			count += 1
			d += step
	return count * step


## Opens (open = true) the named doors, or every door when names is empty; closes the rest.
func _set_doors(names: Array, open: bool) -> void:
	for region: NavigationRegion3D in nav.get_node("Doors").get_children():
		region.enabled = (region.name in names) == open if not names.is_empty() else open
	await _settle()


## Waits until the navigation map has taken the latest changes (regions sync in the background).
func _settle() -> void:
	var it := NavigationServer3D.map_get_iteration_id(map)
	var frames := 0
	while NavigationServer3D.map_get_iteration_id(map) == it and frames < 600:
		await physics_frame
		frames += 1
	for i in 30:
		await physics_frame
