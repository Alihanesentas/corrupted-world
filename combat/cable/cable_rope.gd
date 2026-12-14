class_name CableRope
extends Node3D
## The data cable's physics, our own Verlet rope: a chain of points that keep
## their speed from frame to frame, fall with gravity and are pulled back to a
## fixed spacing. Point 0 sits on the anchor (the hand). The tip can be held
## at a target, softly or hard, which is how attacks swing it and how it hangs
## from the hip at rest. Drawing is CableMesh's job.

@export var anchor: Node3D
@export_range(3, 64) var point_count: int = 16
## Cable length in metres; attacks change it at run time.
@export var length: float = 1.0
@export var gravity: float = 9.8
## Share of speed kept each step (1 = no air drag).
@export_range(0.0, 1.0) var damping: float = 0.96
## Constraint passes per step; more = stiffer cable.
@export_range(1, 32) var iterations: int = 16
## Collision mask for the floor ray (world = 1).
@export_flags_3d_physics var floor_mask: int = 1
## Points stay this far above the floor (the cable's radius).
@export var floor_offset: float = 0.03

## World positions, point 0 = anchor end.
var points: PackedVector3Array = []
## While true the last point is held at tip_target.
var tip_pinned: bool = false
var tip_target: Vector3 = Vector3.ZERO
## Share of the gap to tip_target the tip closes each step (1 = jumps there).
## Below 1 the tip keeps its speed, so it lags behind a fast target and
## overshoots when the target stops: the whip feel.
var tip_stiffness: float = 1.0

var _previous: PackedVector3Array = []


func _ready() -> void:
	top_level = true  # points are world space; the node itself does not move
	reset_points()


func _physics_process(delta: float) -> void:
	step(delta, _floor_height())


## Lays the cable straight down from the anchor, at rest.
func reset_points() -> void:
	points.resize(point_count)
	_previous.resize(point_count)
	var start := _anchor_position()
	var spacing := segment_length()
	for i in point_count:
		points[i] = start + Vector3.DOWN * spacing * i
		_previous[i] = points[i]


## Lets go of the tip, keeping only `keep` (0..1) of every point's speed, so a
## released cable does not fly on far past where it was pinned.
func release_tip(keep: float) -> void:
	tip_pinned = false
	for i in point_count:
		_previous[i] = points[i].lerp(_previous[i], keep)


func segment_length() -> float:
	return length / float(point_count - 1)


func tip() -> Vector3:
	return points[point_count - 1]


## One simulation step. floor_y = -INF means no floor below.
func step(delta: float, floor_y: float) -> void:
	_integrate(delta)
	for pass_index in iterations:
		_satisfy_constraints((iterations - 1 - pass_index) % 2 == 1)  # last pass runs from the hand
	_collide_floor(floor_y)


## Verlet: new = now + (now - before) * damping + gravity * dt².
func _integrate(delta: float) -> void:
	var fall := Vector3.DOWN * gravity * delta * delta
	for i in range(1, point_count):
		var now := points[i]
		points[i] = now + (now - _previous[i]) * damping + fall
		_previous[i] = now
	points[0] = _anchor_position()
	_previous[0] = points[0]
	if tip_pinned:
		var last := point_count - 1
		points[last] = points[last].lerp(tip_target, tip_stiffness)


## Pulls every neighbour pair back to the segment length. Fixed ends
## (anchor, pinned tip) do not move, so their neighbour takes the full fix.
## Passes alternate direction so the error does not pile up at one end.
func _satisfy_constraints(backwards: bool) -> void:
	var spacing := segment_length()
	var last := point_count - 1
	for k in last:
		var i := last - 1 - k if backwards else k
		var a := points[i]
		var b := points[i + 1]
		var gap := b - a
		var dist := gap.length()
		if dist < 0.00001:
			continue
		var fix := gap * ((dist - spacing) / dist)
		var a_fixed := i == 0
		var b_fixed := tip_pinned and i + 1 == last
		if a_fixed and b_fixed:
			continue
		if a_fixed:
			points[i + 1] = b - fix
		elif b_fixed:
			points[i] = a + fix
		else:
			points[i] = a + fix * 0.5
			points[i + 1] = b - fix * 0.5


func _collide_floor(floor_y: float) -> void:
	if floor_y == -INF:
		return
	var lowest := floor_y + floor_offset
	for i in range(1, point_count):
		if points[i].y < lowest:
			points[i].y = lowest
			# Friction: the point loses most of its sideways slide on the floor.
			_previous[i] = points[i].lerp(_previous[i], 0.3)
			_previous[i].y = lowest


## One ray straight down from the anchor; -INF if nothing within 4 m.
func _floor_height() -> float:
	var from := _anchor_position()
	var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 4.0, floor_mask)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return hit.position.y if hit else -INF


func _anchor_position() -> Vector3:
	return anchor.global_position if anchor else global_position
