## One of the three loose documents. The carried copy is a HUD icon only.
extends Node3D

const Art := preload("res://world/regions/recycle_bin/recycle_art.gd")
const TITLES := ["old_report.txt", "duplicate_log.txt", "unused_backup.bak"]

@export_enum("Report", "Log", "Backup") var kind: int = 0
@onready var reach: Interactable = $Interactable


func _ready() -> void:
	var paper := Art.document(kind)
	paper.rotation = Vector3(0.28, -0.3 + kind * 0.3, 0.0)
	paper.position.y = 0.21
	add_child(paper)
	reach.action_text = "Pick up " + TITLES[kind]
