class_name EnemyAlarm
extends Node3D
## Passes "the player is here" from one enemy to the enemies near it (5.3). Not tied to any
## enemy type: Bug uses it now, Worm (5.5) gets the same node. Like Perception it only reports;
## what an alarmed enemy does is decided in its own states.
## Transport: every EnemyAlarm joins the "enemy_alarm" group and raise() walks that group, so
## no autoload or Events signal is needed (y, 14 Dec). Put it on the enemy's root, at its feet.

## The group every alarm component joins; raise() looks for receivers here.
const GROUP := &"enemy_alarm"
const _RING_COLOR := Color(1.0, 0.25, 0.2, 0.6)
const _RING_WIDTH := 0.12
const _RING_LIFT := 0.05

## This enemy raised an alarm: target_position is where it saw the target.
signal alarm_raised(target_position: Vector3, alarmed: int)
## Another enemy's alarm reached this one.
signal alarm_received(target_position: Vector3, from: EnemyAlarm)

## Off: it neither raises nor receives (a dead enemy turns it off).
@export var enabled: bool = true

@export_group("Reach")
## How far an alarm carries, in metres (y, 14 Dec: 12, the same as sight).
@export var radius: float = 12.0
## A wall between the two enemies multiplies the reach by this (y, 14 Dec: 0.5, as hearing).
@export_range(0.0, 1.0) var wall_muffle: float = 0.5
## What counts as a wall. Only the static world (layer 1), as for sight.
@export_flags_3d_physics var blocking_mask: int = 1
## The wall check runs this far above both enemies' feet, so the floor does not count.
@export var check_height: float = 1.0

@export_group("Cooldown")
## Seconds after raising an alarm before this enemy may raise another (y, 14 Dec: 5).
@export var raise_cooldown: float = 5.0
## Seconds after receiving an alarm before this enemy listens to another (y, 14 Dec: 5).
@export var receive_cooldown: float = 5.0

@export_group("Mark")
## Shows a "!" over the enemy when it raises an alarm.
@export var show_mark: bool = true
## Seconds the "!" stays.
@export var mark_time: float = 1.0
## Height of the "!" above the enemy's feet.
@export var mark_height: float = 1.6

@export_group("Debug")
## On raise: a ring of the radius and a line to every enemy alarmed (debug builds only).
@export var debug_draw: bool = false
@export_range(0.1, 3.0, 0.05) var debug_draw_time: float = 1.0

## Set by EnemyDebug while the F1 view is on its FULL level (works in exports too).
var debug_forced: bool = false

## Seconds until this enemy may raise / receive again (game time, follows Engine.time_scale).
var raise_cooldown_left: float = 0.0
var receive_cooldown_left: float = 0.0

var _mark: Label3D
var _mark_left: float = 0.0


func _ready() -> void:
	add_to_group(GROUP)
	if show_mark:
		_mark = Label3D.new()
		_mark.text = "!"
		_mark.font_size = 96
		_mark.modulate = Color(1.0, 0.3, 0.2)
		_mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_mark.no_depth_test = true
		_mark.position = Vector3.UP * mark_height
		_mark.visible = false
		add_child(_mark)


func _physics_process(delta: float) -> void:
	raise_cooldown_left = maxf(raise_cooldown_left - delta, 0.0)
	receive_cooldown_left = maxf(receive_cooldown_left - delta, 0.0)
	if _mark_left > 0.0:
		_mark_left -= delta
		if _mark_left <= 0.0:
			_mark.visible = false


## Warns every enemy within reach that the target is at target_position.
## Returns how many were warned; 0 while disabled or cooling down.
func raise(target_position: Vector3) -> int:
	if not enabled or raise_cooldown_left > 0.0:
		return 0
	raise_cooldown_left = raise_cooldown
	var reached: Array[EnemyAlarm] = []
	for node in get_tree().get_nodes_in_group(GROUP):
		var other := node as EnemyAlarm
		if other != null and other != self and other.enabled and _can_reach(other):
			if other.receive(target_position, self):
				reached.append(other)
	if _mark != null:
		_mark.visible = true
		_mark_left = mark_time
	if (debug_draw and OS.is_debug_build()) or debug_forced:
		_draw(reached)
	alarm_raised.emit(target_position, reached.size())
	return reached.size()


## Called by another enemy's raise(). Returns false if this one is off or still cooling down.
func receive(target_position: Vector3, from: EnemyAlarm) -> bool:
	if not enabled or receive_cooldown_left > 0.0:
		return false
	receive_cooldown_left = receive_cooldown
	alarm_received.emit(target_position, from)
	return true


## Within radius, or within radius × wall_muffle if a wall is in between.
## Cheap distance test first; the raycast only when it could change the answer.
func _can_reach(other: EnemyAlarm) -> bool:
	var distance := global_position.distance_to(other.global_position)
	if distance > radius:
		return false
	if distance <= radius * wall_muffle:
		return true
	var lift := Vector3.UP * check_height
	var query := PhysicsRayQueryParameters3D.create(global_position + lift, other.global_position + lift, blocking_mask)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## A flat ring of the radius and a line to each enemy warned, both fading out.
func _draw(reached: Array[EnemyAlarm]) -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = _RING_COLOR
	var ring := TorusMesh.new()
	ring.inner_radius = maxf(radius - _RING_WIDTH, 0.0)
	ring.outer_radius = radius
	ring.rings = 48
	ring.ring_segments = 4
	ring.material = mat
	var lines := ImmediateMesh.new()
	if not reached.is_empty():
		lines.surface_begin(Mesh.PRIMITIVE_LINES, mat)
		var lift := Vector3.UP * check_height
		for other in reached:
			lines.surface_add_vertex(global_position + lift)
			lines.surface_add_vertex(other.global_position + lift)
		lines.surface_end()
	for mesh: Mesh in [ring, lines]:
		var shape := MeshInstance3D.new()
		shape.mesh = mesh
		shape.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Stays where the alarm was raised, even if the enemy walks on.
		shape.top_level = true
		add_child(shape)
		# The lines are in world space already; the ring is centred on the enemy.
		shape.global_position = global_position + Vector3(0.0, _RING_LIFT, 0.0) if mesh == ring else Vector3.ZERO
		var tween := shape.create_tween()
		tween.tween_property(mat, "albedo_color:a", 0.0, debug_draw_time)
		tween.tween_callback(shape.queue_free)
