class_name Hitbox
extends Area3D
## The damaging part of an attack (cable strike, Bug bite). It does not look for
## targets itself: Hurtboxes detect it. Switch it on only during the attack's
## active frames; each switch-on can hit a target once.
## Layer: player_hitbox (5) or enemy_hitbox (6). Mask: none.

@export var damage: int = 10
## Push strength the hit target receives, away from this hitbox.
@export var knockback: float = 4.0
## Real seconds of hitstop when this hitbox connects (4.7). 0 = none.
@export_range(0.0, 0.3) var hit_stop: float = 0.05
## Camera shake (trauma, 0-1) when this hitbox connects (4.7).
@export_range(0.0, 1.0) var shake: float = 0.2
@export var active_on_start: bool = false

## Limits hits to a cone around arc_origin's facing (+Z), arc_degrees wide in total.
## 360 or no origin = no limit. The attacker sets both per attack (PlayerCombat).
var arc_degrees: float = 360.0
var arc_origin: Node3D


func _ready() -> void:
	monitoring = false
	monitorable = active_on_start
	add_child(HitboxDebugView.new())  # hidden until debug_hitboxes (F3) is pressed


## Deferred, because attacks are often switched inside physics callbacks.
func set_active(on: bool) -> void:
	set_deferred("monitorable", on)


func is_active() -> bool:
	return monitorable


## True when `point` lies inside the hit's arc (flat, height ignored).
func reaches(point: Vector3) -> bool:
	if arc_origin == null or arc_degrees >= 360.0:
		return true
	var to_point := point - arc_origin.global_position
	to_point.y = 0.0
	if to_point.length_squared() < 0.0001:
		return true
	var facing := arc_origin.global_basis.z
	facing.y = 0.0
	var angle := rad_to_deg(facing.angle_to(to_point))
	return angle <= arc_degrees * 0.5
