extends SceneTree
## Headless test for the HUD's ObjectiveIndicator (6.3, x 17 Dec 2026): the goal line follows
## Events.objective_changed (text, distance in metres, hidden with no goal); the arrow is a "v"
## over a goal on screen, sits on the edge and points the way for a goal off to the side, and
## points away from the screen's middle for a goal behind the camera; edge_point stops a ray
## at the rectangle.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_objective_indicator.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

const EXPECTED_CHECKS := 13

var failures := 0
var checks := 0
var events: Node
var indicator: Control
var camera: Camera3D
var goal: Node3D
var player: Node3D


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	events = root.get_node("Events")
	root.size = Vector2i(1280, 720)
	camera = Camera3D.new()
	root.add_child(camera)
	camera.global_position = Vector3(0, 10, 10)
	camera.look_at(Vector3.ZERO)
	camera.make_current()
	player = Node3D.new()
	player.add_to_group("player")
	root.add_child(player)
	goal = Node3D.new()
	root.add_child(goal)
	var layer := CanvasLayer.new()
	root.add_child(layer)
	indicator = load("res://ui/hud/objective_indicator.tscn").instantiate()
	layer.add_child(indicator)
	await _frames(2)

	var goal_label: Label = indicator.get_node("%Goal")
	var arrow: Label = indicator.get_node("%Arrow")
	_check("no goal: line and arrow hidden", not goal_label.visible and not arrow.visible)

	goal.global_position = Vector3(0, 0, -2)
	player.global_position = Vector3(0, 0, 10)
	events.objective_changed.emit(&"memory", "Repair MEMORY", goal)
	await _frames(2)
	_check("goal line shows the text", goal_label.visible and goal_label.text.contains("> Repair MEMORY"))
	_check("goal line shows the distance (12 m)", goal_label.text.contains("12 m"))
	_check("goal in view: arrow is the marker over it", arrow.visible and arrow.text == "v" and not indicator.on_edge)
	var expected := camera.unproject_position(goal.global_position + Vector3.UP * indicator.marker_height)
	_check("marker sits over the goal", (arrow.position + arrow.size * 0.5).distance_to(expected) < 1.5)

	goal.global_position = Vector3(200, 0, 0)
	await _frames(2)
	var view := indicator.get_viewport_rect()
	var centre := arrow.position + arrow.size * 0.5
	_check("goal far right: arrow on the edge", indicator.on_edge and arrow.text == ">")
	_check("edge arrow at the right margin", absf(centre.x - (view.end.x - indicator.edge_margin)) < 1.5)
	_check("edge arrow points right", absf(wrapf(arrow.rotation, -PI, PI)) < 0.6)

	goal.global_position = Vector3(0, 0, 60)  # behind the camera
	await _frames(2)
	centre = arrow.position + arrow.size * 0.5
	_check("goal behind: arrow on the edge", indicator.on_edge)
	_check("goal behind: arrow in the lower half, pointing down", centre.y > view.get_center().y and sin(arrow.rotation) > 0.5)

	events.objective_changed.emit(&"", "", null)
	await _frames(1)
	_check("goal cleared: hidden again", not goal_label.visible and not arrow.visible)

	var rect := Rect2(0, 0, 100, 50)
	var script: GDScript = load("res://ui/hud/objective_indicator.gd")
	_check("edge_point: ray right stops at the right side", script.edge_point(Vector2(50, 25), Vector2.RIGHT, rect).is_equal_approx(Vector2(100, 25)))
	_check("edge_point: diagonal stops at the bottom first", script.edge_point(Vector2(50, 25), Vector2(1, 1), rect).is_equal_approx(Vector2(75, 50)))

	_check("all %d checks ran (got %d)" % [EXPECTED_CHECKS, checks], checks == EXPECTED_CHECKS)
	print("RESULT: ", "OK" if failures == 0 else "%d FAILED" % failures)
	quit(1 if failures > 0 else 0)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _check(label: String, ok: bool) -> void:
	checks += 1
	if not ok:
		failures += 1
	print(("PASS  " if ok else "FAIL  ") + label)
