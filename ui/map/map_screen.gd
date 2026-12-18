class_name MapScreen
extends CanvasLayer
## Map screen (8.5, x 17 Dec 2026): `open_map` (M) opens a full-screen ASCII map of the level,
## M or Esc closes it. No minimap (x's call). The game pauses while it is open, like the
## inventory, and it does not open over the pause menu or another screen that paused the game.
##
## What it draws (x's decisions, 17 Dec 2026, all "a"):
## - the walk map (navmesh) as a text grid (MapGrid), each area in its own glyph and colour;
##   it is rebuilt from the baked navmesh, so the map follows the world without hand drawing;
## - the whole level from the start (no fog of war), one zoom, no pan;
## - the player as an arrow that points where they face, the current goal (X), repair
##   terminals (T), area names, and each region's repair state ([OK] bright, [--] dim).
## The goal comes from Events.objective_changed (ObjectiveTracker); repair state from RegionState.

## Walk maps to draw. Only the main navmesh by default: the door pieces include hidden walls.
@export var nav_meshes: Array[NavigationMesh] = [preload("res://world/navigation/world_navmesh.res")]
## Where the area nodes and repair terminals are. Empty: the running scene.
@export var world: Node
## Text columns across the whole level.
@export var columns: int = 96
## Floor colour for walkable cells that belong to no area (corridors).
@export var corridor_colour: Color = Color(0.42, 0.45, 0.44)
## How much darker an unrepaired region is drawn.
@export_range(0.0, 1.0) var unrepaired_dim: float = 0.55

## Areas on the map: the node's name in the world, label, floor glyph, colour, the region
## flag it shows (empty: none) and how far from the node's origin a cell still counts as the
## area (metres). A cell goes to the nearest area in reach; walkable cells in none are corridor.
const AREAS: Array[Dictionary] = [
	{"node": "Hub", "label": "HUB", "glyph": ":", "colour": Color(0.92, 0.93, 0.9), "region": &"", "reach": 17.0},
	{"node": "Memory", "label": "MEMORY", "glyph": "=", "colour": Color(0.35, 0.95, 0.45), "region": &"memory", "reach": 29.0},
	{"node": "Network", "label": "NETWORK", "glyph": "+", "colour": Color(0.3, 0.85, 0.95), "region": &"network", "reach": 29.0},
	{"node": "Storage", "label": "STORAGE", "glyph": "#", "colour": Color(1.0, 0.72, 0.25), "region": &"storage", "reach": 29.0},
	{"node": "Core", "label": "CORE", "glyph": "%", "colour": Color(1.0, 0.3, 0.28), "region": &"", "reach": 17.0},
	{"node": "Quarantine", "label": "", "glyph": ".", "colour": Color(0.6, 0.62, 0.6), "region": &"", "reach": 10.0},
	{"node": "DeadLink", "label": "", "glyph": ".", "colour": Color(0.6, 0.62, 0.6), "region": &"", "reach": 10.0},
	{"node": "RecycleBin", "label": "", "glyph": ".", "colour": Color(0.6, 0.62, 0.6), "region": &"", "reach": 10.0},
]
const PLAYER_COLOUR := Color(1, 1, 1)
const GOAL_COLOUR := Color(1.0, 0.95, 0.3)
const TERMINAL_COLOUR := Color(0.95, 0.98, 1.0)

@onready var _map: RichTextLabel = %MapText
@onready var _goal: Label = %Goal
@onready var _legend: Label = %Legend

var grid: MapGrid
## Area index per cell (-1: corridor or empty), same order as grid.cells.
var area_of_cell := PackedInt32Array()
## Where each area's node is in world x/z (missing areas are left out).
var area_centres: Dictionary[int, Vector2] = {}
var goal_text: String = ""
var goal_target: Node3D = null


func _ready() -> void:
	visible = false
	Events.objective_changed.connect(_on_objective_changed)
	get_viewport().size_changed.connect(_fit_font)
	# `-- --map` on the command line starts with it open (screenshots).
	if OS.get_cmdline_user_args().has("--map"):
		_set_open.call_deferred(true)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("open_map"):
		_set_open(not visible)
		get_viewport().set_input_as_handled()
	elif visible and event.is_action_pressed("pause"):
		_set_open(false)
		get_viewport().set_input_as_handled()


func is_open() -> bool:
	return visible


func _set_open(open: bool) -> void:
	# Not over the pause menu, the inventory or other screens that paused the game.
	if open and get_tree().paused:
		return
	if open and grid == null:
		build()
	if open:
		redraw()
	visible = open
	get_tree().paused = open


## Builds the grid from the walk map and gives every cell its area. Called on the first open
## (the world is fully in the tree by then); tests call it directly.
func build() -> void:
	grid = MapGrid.from_navmeshes(nav_meshes, columns, _glyph_aspect())
	area_centres.clear()
	var root := _world_root()
	for i in AREAS.size():
		var node := root.find_child(AREAS[i]["node"], true, false) as Node3D if root else null
		if node:
			area_centres[i] = Vector2(node.global_position.x, node.global_position.z)
	area_of_cell.resize(grid.columns * grid.rows)
	area_of_cell.fill(-1)
	for row in grid.rows:
		for column in grid.columns:
			var cell := Vector2i(column, row)
			if grid.is_walkable(cell):
				area_of_cell[row * grid.columns + column] = _nearest_area(grid.cell_centre(cell))


## Draws the map again with the player, goal, terminals and repair state as they are now.
func redraw() -> void:
	if grid == null or grid.columns == 0:
		_map.text = "no walk map"
		return
	var page := MapText.new(grid.columns, grid.rows, corridor_colour)
	for row in grid.rows:
		for column in grid.columns:
			var cell := Vector2i(column, row)
			var area := area_of_cell[row * grid.columns + column]
			if area >= 0:
				page.set_cell(cell, AREAS[area]["glyph"], _area_colour(area).darkened(0.25))
			elif grid.is_walkable(cell):
				page.set_cell(cell, ".", corridor_colour)
	var terminals: Array[Vector2i] = []
	for terminal in terminal_positions():
		terminals.append(grid.clamp_cell(grid.cell_of(terminal)))
	for i in area_centres:
		var label := label_for(i)
		if not label.is_empty():
			var centre := grid.clamp_cell(grid.cell_of(Vector3(area_centres[i].x, 0, area_centres[i].y)))
			page.stamp(label, page.label_cell(label, centre, terminals), _area_colour(i).lightened(0.2))
	for cell in terminals:
		page.set_cell(cell, "T", TERMINAL_COLOUR)
	if is_instance_valid(goal_target) and goal_target.is_inside_tree():
		page.set_cell(grid.clamp_cell(grid.cell_of(goal_target.global_position)), "X", GOAL_COLOUR)
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	if player:
		page.set_cell(grid.clamp_cell(grid.cell_of(player.global_position)),
				MapText.arrow_for(_facing(player)), PLAYER_COLOUR)
	_map.text = page.to_bbcode()
	_goal.text = "> %s" % goal_text if not goal_text.is_empty() else "> no goal"
	_legend.text = "^ you    X goal    T terminal    [OK] repaired    [--] corrupted    M / Esc close"
	_fit_font()


## An area's label with its repair state, e.g. "MEMORY [OK]"; "" for areas without a label.
func label_for(area: int) -> String:
	var label: String = AREAS[area]["label"]
	var region: StringName = AREAS[area]["region"]
	if label.is_empty() or region == &"":
		return label
	return "%s %s" % [label, "[OK]" if RegionState.is_repaired(region) else "[--]"]


## World positions of every repair terminal under the world.
func terminal_positions() -> Array[Vector3]:
	var out: Array[Vector3] = []
	var root := _world_root()
	if root == null:
		return out
	for node in root.find_children("*", "", true, false):
		if node is RepairTerminal:
			var body: Node = node
			# RepairTerminal is a plain Node on the terminal's body: use the nearest 3D parent.
			while body and not body is Node3D:
				body = body.get_parent()
			if body:
				out.append((body as Node3D).global_position)
	return out


func _on_objective_changed(_id: StringName, text: String, target: Node3D) -> void:
	goal_text = text
	goal_target = target
	if visible:
		redraw()


func _area_colour(area: int) -> Color:
	var colour: Color = AREAS[area]["colour"]
	var region: StringName = AREAS[area]["region"]
	if region != &"" and not RegionState.is_repaired(region):
		return colour.darkened(unrepaired_dim)
	return colour


func _nearest_area(point: Vector2) -> int:
	var best := -1
	var best_distance := INF
	for i in area_centres:
		var distance := point.distance_to(area_centres[i])
		if distance <= float(AREAS[i]["reach"]) and distance < best_distance:
			best = i
			best_distance = distance
	return best


func _facing(player: Node3D) -> Vector3:
	if player.has_method(&"forward"):
		return player.call(&"forward")
	return -player.global_basis.z


func _world_root() -> Node:
	if world:
		return world
	return get_tree().current_scene


## Width over line height of one glyph of the map's font.
func _glyph_aspect() -> float:
	var font := _map.get_theme_font(&"normal_font")
	var size := 16
	var height := font.get_height(size)
	if height <= 0.0:
		return 0.5
	return font.get_char_size("M".unicode_at(0), size).x / height


## Picks the biggest font size that fits the whole grid on the screen.
func _fit_font() -> void:
	if grid == null or grid.columns == 0 or not is_inside_tree():
		return
	var font := _map.get_theme_font(&"normal_font")
	var reference := 16
	var glyph := Vector2(font.get_char_size("M".unicode_at(0), reference).x, font.get_height(reference))
	var room := get_viewport().get_visible_rect().size * Vector2(0.92, 0.78)
	var scale := minf(room.x / (grid.columns * glyph.x), room.y / (grid.rows * glyph.y))
	_map.add_theme_font_size_override(&"normal_font_size", clampi(floori(reference * scale), 6, 24))
