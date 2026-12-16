class_name GlitchZone
extends Node3D
## A patch of corrupted floor the Virus throws in phase 2-3 (x 16 Dec 2026: 2a). It blinks
## for telegraph_time (the warning: step out), then hurts whoever stands in it every tick for
## active_time, then frees itself. The Hitbox is switched on for one short pulse per tick,
## because each switch-on can hit a target once.

@export var telegraph_time: float = 1.0
@export var active_time: float = 3.5
@export var tick: float = 0.5
## Seconds the hitbox stays on in each tick.
@export var pulse_time: float = 0.1
@export var damage: int = 6
@export var warn_colour: Color = Color(1.0, 0.2, 0.75, 0.35)
@export var active_colour: Color = Color(1.0, 0.15, 0.6, 0.9)

@onready var hitbox: Hitbox = $Hitbox
@onready var disc: MeshInstance3D = $Disc

var _time: float = 0.0
var _material: StandardMaterial3D


func _ready() -> void:
	hitbox.damage = damage
	hitbox.set_active(false)
	_material = (disc.material_override as StandardMaterial3D).duplicate()
	disc.material_override = _material


func is_active() -> bool:
	return _time >= telegraph_time


func _physics_process(delta: float) -> void:
	_time += delta
	if _time >= telegraph_time + active_time:
		hitbox.set_active(false)
		queue_free()
		return
	if not is_active():
		# Blinks faster as the warning runs out.
		var blink := sin(_time * lerpf(10.0, 30.0, _time / telegraph_time)) > 0.0
		_material.albedo_color = warn_colour if blink else Color(warn_colour, 0.1)
		return
	var in_tick := fmod(_time - telegraph_time, tick)
	hitbox.set_active(in_tick < pulse_time)
	_material.albedo_color = active_colour if in_tick < tick * 0.5 else active_colour.darkened(0.4)
