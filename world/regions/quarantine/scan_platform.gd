## A ground-level scanner. Only uninterrupted time on the plate counts.
extends Node3D

const Art := preload("res://world/regions/quarantine/quarantine_art.gd")

signal progress(percent: int)

@export var duration: float = 3.0
@export var radius: float = 1.45
var elapsed: float = 0.0
var _beam: MeshInstance3D
var _percent: int = -1


func _ready() -> void:
	var plate := CylinderMesh.new()
	plate.top_radius = radius
	plate.bottom_radius = radius
	plate.height = 0.055
	plate.radial_segments = 12
	var base := MeshInstance3D.new()
	base.mesh = plate
	base.position.y = 0.035
	base.material_override = Art.paint(Art.INK)
	add_child(base)
	var marks: Array[Transform3D] = []
	for i in 12:
		var pose := Basis(Vector3.UP, TAU * i / 12.0)
		marks.append(Transform3D(pose.scaled_local(Vector3(radius * 0.43, 0.05, 0.14)),
			pose * Vector3(0, 0.09, radius - 0.14)))
	Art.batch(self, "ScanRing", marks, Art.CYAN)
	Art.sign_text(self, Vector3(0, 0.11, 0), "SCAN", 0.56, Art.CYAN).rotation.x = -PI / 2
	_beam = Art.box(self, Vector3.ZERO, Vector3(2.0, 0.06, 0.15), Art.CYAN)
	Art.tag(_beam, Art.CYAN)
	_beam.hide()


func advance(point: Vector3, delta: float) -> bool:
	var local := to_local(point)
	if absf(local.y) > 0.3 or Vector2(local.x, local.z).length() > radius:
		cancel()
		return false
	if elapsed == 0.0:
		Sfx.play(&"ui/gen/ping", global_position)
		_beam.show()
	elapsed += delta
	var fraction := minf(elapsed / maxf(duration, 0.01), 1.0)
	_beam.position = Vector3(0, 0.17, -cos(fraction * TAU * 2.5))
	var percent := int(100.0 * fraction)
	if percent != _percent:
		_percent = percent
		progress.emit(percent)
	if fraction < 1.0:
		return false
	cancel()
	return true


func cancel() -> void:
	if elapsed > 0.0:
		elapsed = 0.0
		_percent = -1
		_beam.hide()
		progress.emit(-1)
