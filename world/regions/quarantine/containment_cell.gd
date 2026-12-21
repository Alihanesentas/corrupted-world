## Visible lock and retracting glass, with a single player blocker for the sealed cell.
extends Node3D

const Art := preload("res://world/regions/quarantine/quarantine_art.gd")

signal opened

@export var number: int = 1
@export var open_time: float = 0.45
@onready var pane: Node3D = $Pane
@onready var blocker: CollisionShape3D = $Shell/Shape
var _lock: Node3D
var _halves: Array[MeshInstance3D] = []
var _lamp: StandardMaterial3D


func _ready() -> void:
	var frame := Node3D.new()
	add_child(frame)
	Art.tag(frame, Color("97def2"), 10, 0.45)
	Art.box(self, Vector3(0, 0.06, 0), Vector3(2.34, 0.12, 1.81), Art.STEEL)
	Art.box(self, Vector3(0, 1.02, -0.84), Vector3(2.18, 2, 0.1), Art.INK)
	var glass := Art.paint(Color(0.26, 0.82, 1.0, 0.14), 0.22)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for side in [-1, 1]:
		Art.box(frame, Vector3(side * 1.09, 1.04, 0.8), Vector3(0.12, 2.08, 0.13), Art.STEEL)
		Art.box(frame, Vector3(side * 1.09, 2.0, 0), Vector3(0.12, 0.12, 1.7), Art.WHITE)
		Art.box($Glass, Vector3(1.08 * side, 1, 0), Vector3(0.04, 1.9, 1.6), Art.CYAN).material_override = glass
	Art.box(frame, Vector3(0, 2.0, 0.78), Vector3(2.18, 0.14, 0.16), Art.WHITE)
	Art.box($Pane/Glass, Vector3(0, 1.0, 0.8), Vector3(2.08, 1.94, 0.04), Art.CYAN).material_override = glass
	for side in [-1, 1]:
		Art.box(pane, Vector3(side * 0.88, 1, 0.83), Vector3(0.048, 1.8, 0.04), Art.CYAN)
		var shine := Art.box(pane, Vector3(side * 0.69, 1.34, 0.84), Vector3(0.052, 0.4, 0.05), Art.WHITE)
		shine.rotation.z = -0.48
	Art.sign_text(self, Vector3(0, 1.51, -0.75), "CELL 0%d" % number, 0.32, Art.WHITE)
	_lock = Node3D.new()
	_lock.position.x = 0.54
	pane.add_child(_lock)
	_lamp = Art.paint(Art.RED, 1.0)
	Art.tag(_lock, Art.RED)
	for side in [-1, 1]:
		var half := Art.box(_lock, Vector3(side * 0.145, 1.8, 0.91), Vector3(0.26, 0.27, 0.09), Art.RED)
		half.material_override = _lamp
		_halves.append(half)
		var pin := Art.box(_lock, Vector3(side * 0.14, 2.04, 0.91), Vector3(0.08, 0.22, 0.09), Art.RED)
		pin.material_override = _lamp
	Art.box(_lock, Vector3(0, 2.15, 0.91), Vector3(0.35, 0.08, 0.09), Art.RED).material_override = _lamp


func breach() -> void:
	var tween := create_tween()
	tween.tween_property(_lamp, ^"emission_energy_multiplier", 4.5, open_time * 0.2)
	for half in _halves:
		tween.parallel().tween_property(half, ^"position:x", half.position.x * 4, open_time * 0.2)
	tween.tween_callback(_lock.hide)
	tween.tween_property(pane, ^"position:y", -2.2, open_time * 0.8).set_trans(Tween.TRANS_QUAD)
	tween.tween_callback(unseal)
	tween.tween_callback(opened.emit)


func unseal() -> void:
	pane.hide()
	blocker.disabled = true
