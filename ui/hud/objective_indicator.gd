class_name ObjectiveIndicator
extends Control
## The goal on the HUD (6.3, x 17 Dec 2026): a terminal line at the top right
## ("OBJECTIVE / > Repair MEMORY  42 m") and an ASCII arrow toward the goal. On screen the
## arrow is a "v" over the goal; off screen (or behind the camera) it sits on the screen's
## edge and points the way. The goal only changes on Events.objective_changed; the arrow is
## placed every frame (it follows the camera), and only while there is a goal to point at.

## Space kept between the arrow and the screen's edge, in pixels.
@export var edge_margin: float = 48.0
## The on-screen marker floats this high over the goal's origin, in metres.
@export var marker_height: float = 2.6
## Glyph over a goal that is on screen.
@export var on_screen_glyph: String = "v"
## Glyph on the edge; drawn pointing right, turned toward the goal.
@export var edge_glyph: String = ">"
## The distance in the goal line, in whole metres. Off = text only.
@export var show_distance: bool = true

@onready var _goal: Label = %Goal
@onready var _arrow: Label = %Arrow

var objective_id: StringName = &""
var objective_text: String = ""
var target: Node3D = null
## True while the arrow sits on the edge (goal off screen or behind the camera).
var on_edge: bool = false

var _player: Node3D = null
var _shown_metres: int = -1


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	Events.objective_changed.connect(set_objective)
	set_objective(&"", "", null)


## Shows a goal ("" text = hide everything). Called by the signal; tests call it directly.
func set_objective(id: StringName, text: String, goal: Node3D) -> void:
	objective_id = id
	objective_text = text
	target = goal
	_shown_metres = -1
	_goal.visible = text != ""
	_arrow.visible = false
	_update_goal_text(-1)
	set_process(text != "" and goal != null)


func _process(_delta: float) -> void:
	if not is_instance_valid(target) or not target.is_inside_tree():
		_arrow.visible = false
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		_arrow.visible = false
		return
	place_arrow(camera, target.global_position + Vector3.UP * marker_height)
	if show_distance:
		if _player == null or not is_instance_valid(_player):
			_player = get_tree().get_first_node_in_group(&"player") as Node3D
		if _player:
			var metres := roundi(_player.global_position.distance_to(target.global_position))
			if metres != _shown_metres:
				_update_goal_text(metres)


## Puts the arrow for a goal at world_point as seen by camera.
func place_arrow(camera: Camera3D, world_point: Vector3) -> void:
	var view := get_viewport_rect()
	var inner := view.grow(-edge_margin)
	if inner.size.x <= 0.0 or inner.size.y <= 0.0:
		inner = Rect2(view.get_center(), Vector2.ZERO)  # a window smaller than the margins
	var screen := camera.unproject_position(world_point)
	var behind := camera.is_position_behind(world_point)
	_arrow.visible = true
	if not behind and inner.has_point(screen):
		on_edge = false
		_arrow.text = on_screen_glyph
		_arrow.rotation = 0.0
		_set_arrow_centre(screen)
		return
	on_edge = true
	var centre := view.get_center()
	var away := screen - centre
	if behind:
		away = -away  # unproject mirrors points behind the camera
	if away.length_squared() < 0.01:
		away = Vector2.DOWN  # straight behind: point down, toward the player's back
	_arrow.text = edge_glyph
	_arrow.rotation = away.angle()
	_set_arrow_centre(edge_point(centre, away, inner))


## Where a ray from centre in direction dir leaves rect (centre must be inside rect).
static func edge_point(centre: Vector2, dir: Vector2, rect: Rect2) -> Vector2:
	var d := dir.normalized()
	var t := INF
	if d.x > 0.0:
		t = minf(t, (rect.end.x - centre.x) / d.x)
	elif d.x < 0.0:
		t = minf(t, (rect.position.x - centre.x) / d.x)
	if d.y > 0.0:
		t = minf(t, (rect.end.y - centre.y) / d.y)
	elif d.y < 0.0:
		t = minf(t, (rect.position.y - centre.y) / d.y)
	if t == INF:
		return centre
	return centre + d * t


func _set_arrow_centre(point: Vector2) -> void:
	_arrow.pivot_offset = _arrow.size * 0.5
	_arrow.position = point - _arrow.size * 0.5


func _update_goal_text(metres: int) -> void:
	_shown_metres = metres
	var line := "> " + objective_text
	if show_distance and metres >= 0:
		line += "  %d m" % metres
	_goal.text = "OBJECTIVE\n" + line
