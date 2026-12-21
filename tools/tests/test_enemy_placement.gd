extends SceneTree
## Headless test for enemy placement (5.10): Bug and Worm counts per region, every enemy and
## patrol point on the walk map and reachable from the hub, and unique checkpoint ids.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_enemy_placement.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

## Loaded at run time, not preloaded: the world holds Interactables, whose script needs
## the Events autoload (architecture.md, tests).
const WORLD_PATH := "res://world/world.tscn"
const NAV := preload("res://world/navigation/world_navigation.tscn")

## A point counts as on the map when the map's closest point is this near.
const ON_MAP := 0.3

## Region node under World/Navigation → [Bugs, Worms, Worm swarm sizes].
const EXPECTED := {
	"Hub": [0, 0, []],
	"Corridors": [0, 0, []],
	"Memory": [6, 0, []],
	"Network": [0, 0, []],  # Guards arrive with the task (test_network_quest).
	"Quarantine": [0, 4, [4]],
	"DeadLink": [2, 3, [3]],
	"RecycleBin": [2, 4, [4]],
	"Storage": [0, 0, []],
	"StorageInteractions": [0, 0, []],
	"Core": [0, 0, []],
}

## Region node → checkpoint ids it should hold.
const CHECKPOINTS := {
	"Memory": [&"memory_entry"],
	"Network": [&"network_entry"],
	"DeadLink": [&"dead_link_entry"],
	"RecycleBin": [&"recycle_bin_entry"],
	"Core": [&"core_entry"],
	"Quarantine": [],
	"Storage": [],
	"StorageInteractions": [&"storage_entry"],
	"Hub": [],
	"Corridors": [],
}

var failures := 0
var world: Node3D
var map: RID
var start: Vector3
## Enemy or patrol point name → its start position, taken before the AI moves anything.
var points: Dictionary[String, Vector3] = {}


func _init() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		failures += 1


func _run() -> void:
	world = (load(WORLD_PATH) as PackedScene).instantiate() as Node3D
	root.add_child(world)
	_collect_points()
	var nav := NAV.instantiate() as Node3D
	root.add_child(nav)
	for door: NavigationRegion3D in nav.get_node("Doors").get_children():
		door.enabled = true
	map = (nav.get_node("Main") as NavigationRegion3D).get_navigation_map()
	start = (world.get_node("Navigation/Hub/Markers/PlayerStart") as Node3D).global_position
	await _settle()

	_test_world_adds_no_map_headless()
	_test_counts()
	_test_on_map()
	_test_checkpoints()
	print("%d failed" % failures)
	quit(1 if failures > 0 else 0)


func _collect_points() -> void:
	for region: Node in world.get_node("Navigation").get_children():
		var enemies := region.get_node_or_null("Enemies")
		if enemies == null:
			continue
		for node in enemies.find_children("*", "", true, false):
			if node is Marker3D or _class_of(node) in [&"Bug", &"Worm"]:
				points["%s/%s" % [region.name, enemies.get_path_to(node)]] = (node as Node3D).global_position


# --- world.gd: a run with no current scene (tests, baker) gets no extra walk map ------

func _test_world_adds_no_map_headless() -> void:
	_check("world adds no walk map without a current scene", world.get_node_or_null("WorldNavigation") == null)


# --- counts per region -------------------------------------------------------------

func _test_counts() -> void:
	for region_name: String in EXPECTED:
		var region := world.get_node("Navigation/" + region_name)
		var want: Array = EXPECTED[region_name]
		var bugs := _of(region, &"Bug").size()
		var worms := _of(region, &"Worm").size()
		_check("%s: %d Bugs (got %d)" % [region_name, want[0], bugs], bugs == want[0])
		_check("%s: %d Worms (got %d)" % [region_name, want[1], worms], worms == want[1])
		var sizes: Array = []
		for swarm in _of(region, &"WormSwarm"):
			sizes.append(_of(swarm, &"Worm").size())
		_check("%s: swarms %s (got %s)" % [region_name, want[2], sizes], sizes == want[2])
	# Region-prefixed names (MemoryBug1, NetworkWorm5 ...): unique across the world, so the F1
	# debug labels, named after their enemy, never clash with a test scene's own Bug or Worm1.
	var seen := {}
	for region_name: String in EXPECTED:
		var region := world.get_node("Navigation/" + region_name)
		var want: Array = EXPECTED[region_name]
		var want_names: Array[String] = []
		for i in want[0]:
			want_names.append("%sBug%d" % [region_name, i + 1])
		for i in want[1]:
			want_names.append("%sWorm%d" % [region_name, i + 1])
		var got: Array[String] = []
		for enemy in _of(region, &"Bug") + _of(region, &"Worm"):
			got.append(String(enemy.name))
			seen[enemy.name] = true
		got.sort()
		want_names.sort()
		_check("%s enemy names %s" % [region_name, want_names], got == want_names)
	var total := _of(world, &"Bug").size() + _of(world, &"Worm").size()
	_check("enemy names unique across the world (%d)" % total, seen.size() == total)
	for bug in _of(world, &"Bug"):
		var patrol: Array = bug.get(&"patrol_points")
		_check("%s has 2 patrol points" % bug.name, patrol.size() == 2 and not patrol.has(null))


# --- on the walk map and reachable --------------------------------------------------

func _test_on_map() -> void:
	var off: Array[String] = []
	var cut_off: Array[String] = []
	for name: String in points:
		var p: Vector3 = points[name]
		var closest := NavigationServer3D.map_get_closest_point(map, p)
		if closest.distance_to(p) > ON_MAP:
			off.append("%s (%.2f m)" % [name, closest.distance_to(p)])
		elif not _reachable(closest):
			cut_off.append(name)
	_check("%d enemies and patrol points on the walk map, off: %s" % [points.size(), off], off.is_empty())
	_check("all of them reachable from the hub (doors open), cut off: %s" % [cut_off], cut_off.is_empty())


func _reachable(goal: Vector3) -> bool:
	var path := NavigationServer3D.map_get_path(map, start, goal, true)
	return not path.is_empty() and path[path.size() - 1].distance_to(goal) < ON_MAP


# --- checkpoints ------------------------------------------------------------------

func _test_checkpoints() -> void:
	var ids: Array[StringName] = []
	for cp in _of(world, &"Checkpoint"):
		ids.append(cp.get(&"id"))
	var unique := {}
	for id in ids:
		unique[id] = true
	_check("checkpoint ids set and unique: %s" % [ids], unique.size() == ids.size() and not ids.has(&""))
	for region_name: String in CHECKPOINTS:
		var got: Array = []
		for cp in _of(world.get_node("Navigation/" + region_name), &"Checkpoint"):
			got.append(cp.get(&"id"))
		_check("%s checkpoints %s (got %s)" % [region_name, CHECKPOINTS[region_name], got], got == CHECKPOINTS[region_name])


## Every node under parent whose script has this class_name.
func _of(parent: Node, class_id: StringName) -> Array[Node]:
	var found: Array[Node] = []
	for node in parent.find_children("*", "", true, false):
		if _class_of(node) == class_id:
			found.append(node)
	return found


## class_name of the node's script, or empty. Classes are matched by name, not compiled into
## this script: Bug, Worm and Checkpoint need the Events autoload to exist first.
func _class_of(node: Node) -> StringName:
	var script := node.get_script() as Script
	return script.get_global_name() if script != null else &""


## Waits until the navigation map has taken the latest changes (regions sync in the background).
func _settle() -> void:
	var it := NavigationServer3D.map_get_iteration_id(map)
	var frames := 0
	while NavigationServer3D.map_get_iteration_id(map) == it and frames < 600:
		await physics_frame
		frames += 1
	for i in 30:
		await physics_frame
