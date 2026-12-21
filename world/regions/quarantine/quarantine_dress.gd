## Striped floor perimeter, wall legends, blinking emissive lamps and a distinct decoy.
extends Node3D

const Art := preload("res://world/regions/quarantine/quarantine_art.gd")

@export var flash_period: float = 1.8
@onready var _fake: Node3D = $"../QuarantineTrojanTrap/FakeFile"
var signs: Array[Label3D] = []


func _ready() -> void:
	_stripes()
	_lamps()
	_decoy()
	var title := Art.sign_text(self, Vector3(0, 2.68, -7.9), "QUARANTINE", 0.82, Art.RED)
	title.rotation.x = -0.42
	signs.append(title)
	var east := Art.sign_text(self, Vector3(7.87, 2.25, -2.6), "QUARANTINE", 0.65, Art.RED)
	east.rotation = Vector3(-0.36, -PI / 2, 0)
	signs.append(east)
	var panel := Node3D.new()
	panel.position = Vector3(-11.3, 1.63, -5.02)
	panel.rotation.x = -0.18
	add_child(panel)
	Art.box(panel, Vector3.ZERO, Vector3(3.88, 2.53, 0.09), Art.INK)
	Art.box(panel, Vector3(0, 1.22, 0.06), Vector3(3.88, 0.09, 0.08), Art.GOLD)
	var instructions := "QUARANTINE PROTOCOL\n01  COLLECT FILE\n02  SCAN FILE\n03  RESTORE CLEAN\n04  DELETE INFECTED\nRESTORE 3 TO UNLOCK"
	signs.append(Art.sign_text(panel, Vector3(0, 0, 0.08), instructions, 0.29, Art.WHITE))
	for station: Node3D in [$"../Interactions/RestoreRack", $"../Interactions/DeleteBin", $"../Interactions/Scanner"]:
		for child in station.get_children():
			if child is Label3D and child.text != "v v v":
				signs.append(child)


func _stripes() -> void:
	var black: Array[Transform3D] = []
	var yellow: Array[Transform3D] = []
	for side in 4:
		var rot := Basis(Vector3.UP, side * PI / 2)
		for i in 32:
			var point := rot * Vector3((i - 15.5) * 0.46, 0.025, -7.36)
			if (point.x < -7 and absf(point.z + 4) < 1.7) or (point.z > 7 and absf(point.x) < 1.2):
				continue
			black.append(Transform3D(rot.scaled_local(Vector3(0.464, 0.026, 0.46)), point))
			var stripe := rot * Basis(Vector3.UP, -0.54)
			yellow.append(Transform3D(stripe.scaled_local(Vector3(0.2, 0.018, 0.51)), point + Vector3.UP * 0.021))
	Art.batch(self, "HazardBlack", black, Color("080909"))
	Art.batch(self, "HazardGold", yellow, Art.GOLD)


func _lamps() -> void:
	var lamp := Art.paint(Art.RED, 0.14)
	for side in [-1, 1]:
		for z in [-7.63, -1.9, 6.95]:
			var at := Vector3(side * 7.68, 2.65, z)
			Art.box(self, at, Vector3(0.61, 0.68, 0.58), Art.INK)
			Art.box(self, at + Vector3(-side * 0.13, 0, 0.1), Vector3(0.63, 0.42, 0.63), Art.RED).material_override = lamp
	var flash := create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	flash.tween_property(lamp, ^"emission_energy_multiplier", 3.3, flash_period * 0.4)
	flash.parallel().tween_property(lamp, ^"albedo_color", Art.RED, flash_period * 0.4).from(Color("4d0e15"))
	flash.tween_property(lamp, ^"emission_energy_multiplier", 0.14, flash_period * 0.6)
	flash.parallel().tween_property(lamp, ^"albedo_color", Color("4d0e15"), flash_period * 0.6)


func _decoy() -> void:
	_fake.get_node(^"Pickup").hide()
	var lure := Node3D.new()
	_fake.add_child(lure)
	Art.tag(lure, Color("eb75ff"), 14, 0.48)
	Art.box(lure, Vector3(0, 0.38, 0), Vector3(0.98, 0.72, 0.86), Art.INK)
	for side in [-1, 1]:
		Art.box(lure, Vector3(0.29 * side, 0.4, 0), Vector3(0.1, 0.76, 0.92), Color("eb75ff"))
	Art.box(lure, Vector3(0, 0.4, 0.45), Vector3(0.32, 0.16, 0.1), Art.GOLD)
	Art.sign_text(lure, Vector3(0, 1, 0), "CACHE", 0.25, Color("eb75ff")).rotation.x = -0.65
