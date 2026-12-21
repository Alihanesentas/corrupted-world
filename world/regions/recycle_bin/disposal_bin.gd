## The same lid and drop animation plays for all three kinds of paper.
extends Node3D

signal discarded

const Art := preload("res://world/regions/recycle_bin/recycle_art.gd")
const STEEL := Color("526471")
const RIM := Color("aec2c6")

@export_range(0.4, 2.0) var duration: float = 0.95
@onready var reach: Interactable = $Interactable
@onready var lid: Node3D = $Lid
var indicators: Array[MeshInstance3D] = []
var _drop: Node3D
var _motion: Tween
var _on := Art.paint(Art.MINT, 1.5)
var _off := Art.paint(Color("35434e"), 0.35)


func _ready() -> void:
	Art.tag(self, 9, RIM, 0.15, true)
	for side in [-1.0, 1.0]:
		Art.box(self, Vector3(1.46, 1.24, 0.1), Vector3(0, 0.65, side * 0.51), STEEL)
		Art.box(self, Vector3(0.12, 1.24, 1.06), Vector3(side * 0.68, 0.65, 0), STEEL)
		Art.box(self, Vector3(1.56, 0.11, 0.11), Vector3(0, 1.29, side * 0.53), Art.MINT)
		Art.box(self, Vector3(0.11, 0.11, 1.08), Vector3(side * 0.72, 1.29, 0), Art.MINT)
	Art.box(self, Vector3(1.4, 0.1, 1.0), Vector3(0, 0.12, 0), Art.INK)
	Art.box(lid, Vector3(1.58, 0.13, 1.2), Vector3(0, 0.05, 0.56), RIM)
	Art.box(lid, Vector3(0.7, 0.1, 0.14), Vector3(0, 0.16, 0.95), Art.INK)
	# Three chasing arrows on the lid.
	var arrows := Node3D.new()
	lid.add_child(arrows)
	arrows.position = Vector3(0, 0.13, 0.48)
	Art.tag(arrows, 10, Art.MINT, 0.75)
	for i in 3:
		var arrow := Node3D.new()
		arrows.add_child(arrow)
		arrow.rotation.y = i * TAU / 3.0
		Art.box(arrow, Vector3(0.42, 0.04, 0.105), Vector3(0, 0, -0.22), Color("12624c"))
		for sign_z in [-1.0, 1.0]:
			Art.box(arrow, Vector3(0.17, 0.045, 0.07),
				Vector3(0.16, 0, -0.22 + sign_z * 0.055), Color("12624c")).rotation.y = sign_z * 0.75
	Art.box(self, Vector3(1.3, 0.5, 0.09), Vector3(0, 0.87, 0.59), Art.INK)
	for i in 3:
		var lamp := Art.box(self, Vector3(0.29, 0.32, 0.13), Vector3((i - 1) * 0.4, 0.88, 0.64), STEEL)
		indicators.append(lamp)
	show_count(0)


func show_count(count: int) -> void:
	for i in indicators.size():
		indicators[i].material_override = _on if i < count else _off


func discard(kind: int) -> void:
	reach.enabled = false
	_drop = Art.document(kind)
	add_child(_drop)
	_drop.position = Vector3(0, 2.55, 0.05)
	_drop.rotation.x = 0.38
	_motion = create_tween()
	_motion.tween_property(lid, ^"rotation:x", -1.9, duration * 0.23).set_trans(Tween.TRANS_SINE)
	_motion.tween_property(_drop, ^"position:y", 0.68, duration * 0.53).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_motion.parallel().tween_property(_drop, ^"rotation:y", TAU, duration * 0.53)
	_motion.parallel().tween_property(_drop, ^"scale", Vector3.ONE * 0.06, duration * 0.53)
	_motion.tween_callback(_consume)
	_motion.tween_property(lid, ^"rotation:x", 0.0, duration * 0.24).set_trans(Tween.TRANS_SINE)


func _consume() -> void:
	_drop.queue_free()
	_drop = null
	Sfx.play(&"ui/gen/toggle_1", global_position, -4.0)
	discarded.emit()


func cancel() -> void:
	if _motion:
		_motion.kill()
	if is_instance_valid(_drop):
		_drop.queue_free()
		_drop = null
	lid.rotation.x = 0.0
