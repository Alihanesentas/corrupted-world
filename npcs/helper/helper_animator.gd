class_name HelperAnimator
extends Node
## Plays the Helper model's idle, walk or run clip from its ground speed, with a short blend.

@export var body: CharacterBody3D
## The imported model; its AnimationPlayer is looked up once.
@export var model: Node3D
@export var idle_clip: StringName = &"RobotArmature|Robot_Idle"
@export var walk_clip: StringName = &"RobotArmature|Robot_Walking"
@export var run_clip: StringName = &"RobotArmature|Robot_Running"
## Ground speeds (m/s) where walking and running start.
@export var walk_from: float = 0.3
@export var run_from: float = 3.5
@export var blend_time: float = 0.2

var _player: AnimationPlayer


func _ready() -> void:
	_player = model.find_child("AnimationPlayer", true, false) as AnimationPlayer


func _process(_delta: float) -> void:
	if _player == null:
		return
	var speed := Vector2(body.velocity.x, body.velocity.z).length()
	var clip := idle_clip
	if speed >= run_from:
		clip = run_clip
	elif speed >= walk_from:
		clip = walk_clip
	if _player.current_animation != clip and _player.has_animation(clip):
		_player.play(clip, blend_time)
