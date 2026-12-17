class_name Guide
extends StaticBody3D
## The Guide NPC in the hub (6.3, x 17 Dec 2026): stands at its spot, turns to the player and
## waves when they come near, and teaches the controls step by step when they talk to it (E).
## Following and leading the way are the Helper's job (6.2); the Guide never walks.
## States (StateMachine children): Idle → Greet (player near) → Teach (talked to) → Greet.
## The body only holds sensors and small helpers; each state decides its own exits.

## The player used the talk Interactable.
signal talked

## What the Guide teaches.
@export var tutorial: Tutorial
## The player inside this distance gets greeted (sets the Sense sphere's radius).
@export var greet_radius: float = 6.0
## The tutorial stops when the player goes farther than this (they skipped it).
@export var leave_radius: float = 15.0
## Turning speed toward the player, per second (lerp weight).
@export var turn_speed: float = 5.0

@export_group("Clips")
@export var idle_clip: StringName = &"Idle"
@export var greet_clip: StringName = &"Interact"
@export var talk_clip: StringName = &"Idle_Talking"
@export var blend_time: float = 0.25

@onready var model: Node3D = $GuideModel
@onready var talk: Interactable = $Talk
@onready var sense: Area3D = $Sense
@onready var runner: TutorialRunner = $TutorialRunner
@onready var machine: StateMachine = $StateMachine

## The player's body while it is inside the Sense sphere, else null.
var player: Node3D = null
## Facing the Guide had at the start; Idle turns back to it.
var home_yaw: float = 0.0
## The player's body once it has come near (kept after it leaves, to measure how far it went).
var known_player: Node3D = null

var _animations: AnimationPlayer


func _ready() -> void:
	home_yaw = rotation.y
	_animations = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var shape := ($Sense/Shape as CollisionShape3D).shape as SphereShape3D
	if shape:
		shape.radius = greet_radius
	sense.body_entered.connect(_on_body_entered)
	sense.body_exited.connect(_on_body_exited)
	talk.interacted.connect(func(_actor: Node3D) -> void: talked.emit())


## Moves the Guide to a spot, facing look_at_point; that facing becomes its home (Idle).
func place_at(spot: Vector3, look_at_point: Vector3) -> void:
	global_position = spot
	var to := look_at_point - spot
	if Vector2(to.x, to.z).length() > 0.01:
		rotation.y = atan2(to.x, to.z)
	home_yaw = rotation.y


func is_player_near() -> bool:
	return player != null and is_instance_valid(player)


## Flat distance to the player (also after it left the Sense sphere); INF before it ever came.
func player_distance() -> float:
	if known_player == null or not is_instance_valid(known_player):
		return INF
	var to := known_player.global_position - global_position
	return Vector2(to.x, to.z).length()


## Turns (yaw only) toward a point, turn_speed per second.
func turn_toward(point: Vector3, delta: float) -> void:
	var to := point - global_position
	if Vector2(to.x, to.z).length() < 0.1:
		return
	turn_to_yaw(atan2(to.x, to.z), delta)


func turn_to_yaw(yaw: float, delta: float) -> void:
	rotation.y = lerp_angle(rotation.y, yaw, clampf(turn_speed * delta, 0.0, 1.0))


## Plays a looping clip (no restart if it already plays).
func play(clip: StringName) -> void:
	if _animations and _animations.has_animation(clip) and _animations.current_animation != clip:
		_animations.play(clip, blend_time)


## Plays a clip once, then back to then_clip.
func play_once(clip: StringName, then_clip: StringName) -> void:
	if _animations == null or not _animations.has_animation(clip):
		play(then_clip)
		return
	_animations.play(clip, blend_time)
	_animations.clear_queue()
	_animations.queue(then_clip)


func current_clip() -> StringName:
	return _animations.current_animation if _animations else &""


func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group(&"player"):
		player = body
		known_player = body


func _on_body_exited(body: Node3D) -> void:
	if body == player:
		player = null
