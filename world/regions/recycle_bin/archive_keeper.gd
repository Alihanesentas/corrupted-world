## A local conversation using only the Guide's visual model, with no tutorial behavior.
extends Node3D

signal briefed
signal key_given

const Art := preload("res://world/regions/recycle_bin/recycle_art.gd")
enum Topic { INTRO, PROGRESS, GIVE_KEY, DONE }

@export var key_seconds: float = 1.6
@onready var talk: Interactable = $Talk
@onready var talker: DialogueTalker = $Talker
@onready var model: Node3D = $Model
@onready var _animation := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
var topic: Topic = Topic.INTRO
var count: int = 0
var _actor: Node3D
var _started: Topic


func _ready() -> void:
	Art.tag(model, 17, Color("afffd3"), 0.55, true)
	# Choose the topic before starting the dialogue. The talker manages focus and range.
	talker.interactable = talk
	talk.interacted.connect(_speak)
	talker.talk_finished.connect(_finish)
	_play(&"Idle")


func _speak(actor: Node3D) -> void:
	var lines: PackedStringArray
	match topic:
		Topic.INTRO:
			lines = ["Three unwanted documents are scattered around this room.",
				"Take one at a time up the east ramp. Cross the bridge to the recycling bin.",
				"Discard all three, then come back for the exit key."]
		Topic.PROGRESS:
			lines = ["%d of 3 documents recycled. Take the rest to the bin across the bridge." % count]
		Topic.GIVE_KEY:
			lines = ["3 of 3 documents recycled. The archive is clean.",
				"Here's the exit key. Use it at the east door."]
		Topic.DONE:
			lines = ["The archive is clean. You'll find the exit on the east side."]
	var branch := DialogueBranch.new()
	for text in lines:
		var line := DialogueLine.new()
		line.text = text
		branch.lines.append(line)
	var dialogue := Dialogue.new()
	dialogue.npc_id = &"archive_keeper"
	dialogue.speaker = "Archive Keeper"
	dialogue.branches.append(branch)
	talker.dialogue = dialogue
	if talker.start(actor):
		_actor = actor
		_started = topic
		var direction := actor.global_position - global_position
		model.rotation.y = atan2(direction.x, direction.z)
		_play(&"Idle_Talking")


func _finish() -> void:
	_play(&"Idle")
	if not is_instance_valid(_actor) or _actor.global_position.distance_to(global_position) > talker.leave_radius:
		return
	var health := _actor.get_node_or_null(^"HealthComponent") as HealthComponent
	if health and health.is_dead():
		return
	if _started == Topic.INTRO:
		topic = Topic.PROGRESS
		briefed.emit()
	elif _started == Topic.GIVE_KEY and topic == Topic.GIVE_KEY:
		topic = Topic.DONE
		_show_key()
		key_given.emit()


func set_count(delivered: int, has_key: bool) -> void:
	count = delivered
	if has_key:
		topic = Topic.DONE
	elif count == 3:
		topic = Topic.GIVE_KEY


func _play(clip: StringName) -> void:
	if _animation and _animation.has_animation(clip):
		_animation.play(clip, 0.2)


func _show_key() -> void:
	var key := Art.key()
	add_child(key)
	key.position = Vector3.UP * 2.35
	key.rotation.x = 0.55
	var tween := create_tween()
	tween.tween_property(key, ^"position:y", 3.0, key_seconds * 0.8).set_trans(Tween.TRANS_SINE)
	tween.parallel().tween_property(key, ^"rotation:y", TAU, key_seconds * 0.8)
	tween.tween_property(key, ^"scale", Vector3.ONE * 0.02, key_seconds * 0.2)
	tween.tween_callback(key.queue_free)
