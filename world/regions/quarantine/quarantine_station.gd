## A restore rack or shredder. A single cancellable animation precedes each delivery.
extends Node3D

const Art := preload("res://world/regions/quarantine/quarantine_art.gd")

signal finished

@export var deletes: bool = false
@export var duration: float = 0.7
@onready var reach: Interactable = $Interactable
var _slots: Array[MeshInstance3D] = []
var _flight: Tween
var _doc: Node3D
var _lamp: StandardMaterial3D
var _chips: Array[MeshInstance3D] = []


func _ready() -> void:
	var tint := Art.RED if deletes else Art.MINT
	var title := "DELETE" if deletes else "RESTORE"
	reach.action_text = "Delete" if deletes else "Restore"
	Art.box(self, Vector3(0, 0.83, 0), Vector3(2.1, 1.66, 0.72), Art.INK)
	var face := Node3D.new()
	add_child(face)
	Art.tag(face, tint, 10, 0.39)
	for side in [-1, 1]:
		Art.box(face, Vector3(0.97 * side, 0.84, 0.37), Vector3(0.1, 1.65, 0.1), tint)
	var legend := Art.sign_text(self, Vector3(0, 1.99, 0.34), title, 0.39, tint)
	legend.rotation = Vector3(-0.65, -rotation.y, 0)
	var shell := StaticBody3D.new()
	shell.collision_layer = 0
	shell.collision_mask = 2
	var shape := CollisionShape3D.new()
	var bounds := BoxShape3D.new()
	bounds.size = Vector3(2.1, 1.66, 0.72)
	shape.shape = bounds
	shape.position.y = 0.83
	shell.add_child(shape)
	add_child(shell)
	if deletes:
		Art.box(face, Vector3(0, 0.91, 0.42), Vector3(1.7, 0.18, 0.2), Art.STEEL)
		for i in 7:
			Art.box(face, Vector3((i - 3) * 0.23, 0.78, 0.41), Vector3(0.15, 0.2, 0.13), Art.GOLD).rotation.z = PI / 4
		var lamp := Art.box(face, Vector3(0, 0.24, 0.39), Vector3(1.6, 0.14, 0.08), Art.RED)
		_lamp = lamp.material_override as StandardMaterial3D
		Art.sign_text(self, Vector3(0, 1.35, 0.41), "v v v", 0.4, tint)
	else:
		for i in 3:
			var y := 0.36 + 0.48 * i
			Art.box(face, Vector3(0, y - 0.18, 0.41), Vector3(1.71, 0.1, 0.23), Art.STEEL)
			_slots.append(Art.box(face, Vector3(0, y, 0.4), Vector3(1.45, 0.18, 0.1), Art.MINT))
		show_count(0)


func show_count(total: int) -> void:
	for i in _slots.size():
		_slots[i].visible = i < total


func accept(kind: int, slot: int) -> void:
	_doc = Art.document(kind)
	_doc.scale = Vector3.ONE * 0.8
	_doc.position = Vector3(0, 1.5, 1.0)
	add_child(_doc)
	_flight = create_tween().set_parallel(true)
	if deletes:
		_flight.tween_property(_doc, ^"position", Vector3(0, 0.78, 0.53), duration)
		_flight.tween_property(_doc, ^"scale", Vector3.ONE * 0.02, duration)
		_flight.tween_property(_lamp, ^"emission_energy_multiplier", 3.0, duration * 0.7)
		for i in 8:
			var chip := Art.box(self, Vector3(0, 0.86, 0.58), Vector3.ONE * 0.09, Art.RED)
			_chips.append(chip)
			var end := Vector3((i - 3.5) * 0.21, 0.22 + 0.08 * (i % 3), 0.81)
			_flight.tween_property(chip, ^"position", end, duration * 0.6).set_delay(duration * 0.4)
	else:
		_flight.tween_property(_doc, ^"position", Vector3(0, 0.36 + 0.48 * slot, 0.37), duration)
		_flight.tween_property(_doc, ^"rotation:x", -PI / 2, duration)
		_flight.tween_property(_doc, ^"scale", Vector3(1, 0.4, 0.5), duration)
	_flight.finished.connect(_finish)


func _finish() -> void:
	_flight = null
	_clear()
	finished.emit()


func cancel() -> void:
	if _flight:
		_flight.kill()
		_flight = null
		_clear()


func _clear() -> void:
	_doc.queue_free()
	if deletes:
		_lamp.emission_energy_multiplier = 0.7
		for chip in _chips:
			chip.queue_free()
		_chips.clear()
