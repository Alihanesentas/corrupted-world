extends SceneTree
## Headless test for the map screen (8.5, x 17 Dec 2026): MapGrid marks the cells the walk map
## covers (thin polygons too) and maps world positions to cells; on the real world each area's
## middle gets its own area, the three repair terminals are found, labels show the repair state
## and turn [OK] after a repair; the player arrow, the goal X and BBCode escaping; M opens the
## map and pauses, M or Esc closes it, and it stays shut while something else paused the game.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_map_screen.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

const EXPECTED_CHECKS := 22

## Loaded at run time: they name autoloads (Events, RegionState), which do not exist yet when
## this script is compiled (architecture.md, tests).
var failures := 0
var checks := 0
var events: Node
var map: CanvasLayer


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	events = root.get_node("Events")
	root.get_node("RegionState").reset()
	var grid_script: GDScript = load("res://ui/map/map_grid.gd")

	# --- MapGrid alone ---
	var square := PackedVector2Array([Vector2(0, 0), Vector2(10, 0), Vector2(10, 10), Vector2(0, 10)])
	var sliver := PackedVector2Array([Vector2(20, 0), Vector2(20.05, 0), Vector2(20, 10)])
	var polygons: Array[PackedVector2Array] = [square, sliver]
	var grid: RefCounted = grid_script.from_polygons(polygons, 30, 0.5, 0.0)
	_check("rows are taller by the glyph aspect", is_equal_approx(grid.cell_size.y, grid.cell_size.x * 2.0))
	_check("inside the square is walkable", grid.is_walkable(grid.cell_of(Vector3(5, 0, 5))))
	_check("between the polygons is not", not grid.is_walkable(grid.cell_of(Vector3(15, 0, 5))))
	_check("a sliver too thin for a cell middle still shows",
			grid.is_walkable(grid.cell_of(Vector3(20.017, 0, 3.333))))
	var cell: Vector2i = grid.cell_of(Vector3(7.2, 3, 4.4))
	_check("a cell's middle falls back in the same cell",
			grid.cell_of(Vector3(grid.cell_centre(cell).x, 0, grid.cell_centre(cell).y)) == cell)

	# --- On the real world ---
	var world: Node3D = load("res://world/world.tscn").instantiate()
	root.add_child(world)
	var player := Node3D.new()  # faces -z (north) like any Node3D without forward()
	player.add_to_group(&"player")
	root.add_child(player)
	player.global_position = Vector3(0, 0, 5)
	map = load("res://ui/map/map_screen.tscn").instantiate()
	map.world = world
	root.add_child(map)
	await _frames(2)
	map.build()
	_check("grid built from the walk map", map.grid.columns == 96 and map.grid.rows > 20)
	var areas_ok := true
	for i in [0, 1, 2, 3, 4]:  # Hub, Memory, Network, Storage, Core
		var centre: Vector2 = map.area_centres.get(i, Vector2(INF, INF))
		var at: Vector2i = map.grid.cell_of(Vector3(centre.x, 0, centre.y))
		# The exact middle may be a wall: look at the nearest walkable cell around it.
		areas_ok = areas_ok and _area_near(at) == i
	_check("hub, regions and Core each colour their own middle", areas_ok)
	_check("three repair terminals found", map.terminal_positions().size() == 3)
	_check("unrepaired region label", map.label_for(1) == "MEMORY [--]")
	events.region_repaired.emit(&"memory")
	await _frames(1)
	_check("repaired region label", map.label_for(1) == "MEMORY [OK]")
	var text_script: GDScript = load("res://ui/map/map_text.gd")
	_check("arrows: ^ > v <", text_script.arrow_for(Vector3(0, 0, -1)) == "^" and text_script.arrow_for(Vector3(1, 0, 0)) == ">"
			and text_script.arrow_for(Vector3(0, 0, 1)) == "v" and text_script.arrow_for(Vector3(-1, 0, 0)) == "<")
	var goal := Node3D.new()
	world.add_child(goal)
	goal.global_position = Vector3(60, 0, 30)
	events.objective_changed.emit(&"network", "Repair NETWORK", goal)
	await _frames(1)
	var page: RefCounted = text_script.new(6, 3)
	page.stamp("[OK]", Vector2i(1, 1), Color.RED)
	_check("BBCode escapes brackets", page.to_bbcode().contains("[lb]OK[rb]"))
	var markers: Array[Vector2i] = [Vector2i(3, 1)]
	_check("a label moves off a marker", page.label_cell("ABC", Vector2i(3, 1), markers).y != 1)

	# --- Opening and closing ---
	root.push_input(_action(&"open_map"))
	await _frames(1)
	_check("M opens the map", map.visible)
	_check("the game pauses while it is open", paused)
	var lines: PackedStringArray = map.get_node("%MapText").get_parsed_text().split("\n")
	_check("player arrow drawn at the player", _char_at(lines, map.grid.cell_of(player.global_position)) == "^")
	_check("goal X drawn at the goal", _char_at(lines, map.grid.cell_of(goal.global_position)) == "X")
	_check("goal line", map.get_node("%Goal").text == "> Repair NETWORK")
	_check("repaired label on the map text", "\n".join(lines).contains("MEMORY [OK]"))
	root.push_input(_action(&"open_map"))
	await _frames(1)
	_check("M again closes it and unpauses", not map.visible and not paused)
	root.push_input(_action(&"open_map"))
	await _frames(1)
	root.push_input(_action(&"pause"))
	await _frames(1)
	_check("Esc closes it without opening the pause menu",
			not map.visible and not paused and root.get_node("GameState").current != root.get_node("GameState").Phase.PAUSED)
	paused = true  # another screen paused the game
	root.push_input(_action(&"open_map"))
	await _frames(1)
	_check("does not open while the game is paused", not map.visible)
	paused = false

	_check("all %d checks ran (got %d)" % [EXPECTED_CHECKS, checks], checks == EXPECTED_CHECKS)
	print("RESULT: ", "OK" if failures == 0 else "%d FAILED" % failures)
	root.get_node("RegionState").reset()
	quit(1 if failures > 0 else 0)


## Area of the nearest walkable cell to `at` (within 3 cells), -2 when none.
func _area_near(at: Vector2i) -> int:
	for radius in 4:
		for dy in range(-radius, radius + 1):
			for dx in range(-radius, radius + 1):
				var c := at + Vector2i(dx, dy)
				if map.grid.is_walkable(c):
					return map.area_of_cell[c.y * map.grid.columns + c.x]
	return -2


func _char_at(lines: PackedStringArray, at: Vector2i) -> String:
	if at.y < 0 or at.y >= lines.size() or at.x < 0 or at.x >= lines[at.y].length():
		return ""
	return lines[at.y][at.x]


func _action(action: StringName) -> InputEventAction:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	return event


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _check(label: String, ok: bool) -> void:
	checks += 1
	if not ok:
		failures += 1
	print(("PASS  " if ok else "FAIL  ") + label)
