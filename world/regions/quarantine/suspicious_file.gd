## File identity and per-visit state. The verdict never changes while the room is alive.
extends Node3D

const Art := preload("res://world/regions/quarantine/quarantine_art.gd")
const TITLES := ["report.txt", "photo.png", "backup.zip", "system.dll", "update.exe"]

@export_range(0, 4) var kind: int = 0
@onready var reach: Interactable = $Interactable
var infected: bool = false
var scanned: bool = false
var picked_once: bool = false
var delivered: bool = false


func _ready() -> void:
	reach.action_text = "Take " + TITLES[kind]
	var doc := Art.document(kind)
	doc.name = "Document"
	doc.position.y = 0.78
	doc.rotation.x = -0.38
	add_child(doc)
	Art.box(self, Vector3(0, 0.048, 0), Vector3(1.04, 0.08, 0.62), Art.INK)
	Art.box(self, Vector3(0, 0.1, 0.27), Vector3(0.79, 0.05, 0.07), Art.WHITE)
