class_name CableDriver
extends Node
## Swings the data cable for cable hits. Each hit has three phases:
## windup (tip pulled to where the move starts), strike (tip pinned to a path
## at full reach during the active window) and recovery (tip let go, cable
## shrinks back to its rest length under its own physics). It also keeps the
## cable's hitbox, a capsule round the last stretch of cable, on the tip.

@export var rope: CableRope
@export var combat: PlayerCombat
@export var body: Node3D
## The cable's hitbox and its capsule shape.
@export var tip_hitbox: Hitbox
@export var tip_shape: CollisionShape3D

@export_group("Feel")
## Hanging length when not attacking.
@export var rest_length: float = 0.75
## Height of the swing above the feet.
@export var strike_height: float = 1.0
## How far from the body the tip waits during the windup.
@export var windup_radius: float = 1.0
## Seconds for the cable to shrink back after a hit.
@export var retract_time: float = 0.2
## Share of the swing's speed the cable keeps when the tip is let go.
@export_range(0.0, 1.0) var release_keep: float = 0.3
## How many segments at the tip the hitbox covers.
@export_range(1, 8) var hit_segments: int = 3

var _attack: AttackData = null
var _t: float = 0.0


func _ready() -> void:
	process_physics_priority = -1  # set the tip target before the rope steps
	combat.attack_started.connect(_on_attack_started)
	rope.length = rest_length


func _physics_process(delta: float) -> void:
	_place_hitbox()
	if _attack != null and combat.current != _attack:  # hit ended or was cancelled
		_attack = null
		_release()
	if _attack != null:
		_t += delta
		_drive()
	if not rope.tip_pinned:
		_retract(delta)


func _on_attack_started(attack: AttackData) -> void:
	if attack.cable_move == AttackData.CableMove.NONE:
		_attack = null
		_release()
		return
	_attack = attack
	_t = 0.0


func _drive() -> void:
	var a := _attack
	if _t < a.active_start:
		_pin_to(_path_point(a, 0.0, windup_radius))
	elif _t < a.active_end:
		var u := (_t - a.active_start) / (a.active_end - a.active_start)
		_pin_to(_path_point(a, u, a.reach))
	else:
		_release()


func _release() -> void:
	if rope.tip_pinned:
		rope.release_tip(release_keep)


## Shrinks the cable toward its rest length (fast at first, then gently).
func _retract(delta: float) -> void:
	if rope.length <= rest_length:
		return
	var shrink := (rope.length - rest_length) * minf(delta / retract_time * 3.0, 1.0)
	rope.length = maxf(rope.length - maxf(shrink, 0.01), rest_length)


## Pins the tip and makes the cable just a little longer than the gap, so it sags.
func _pin_to(target: Vector3) -> void:
	rope.tip_pinned = true
	rope.tip_target = target
	rope.length = rope.points[0].distance_to(target) * 1.05


## World point on the hit's path at progress u (0..1) and distance r from the body.
## Angles are measured from the body's facing (+Z) toward its left (+X).
func _path_point(a: AttackData, u: float, r: float) -> Vector3:
	var angle := 0.0
	var height := strike_height
	match a.cable_move:
		AttackData.CableMove.LASH_TO_RIGHT:
			angle = lerpf(deg_to_rad(70.0), deg_to_rad(-70.0), u)
		AttackData.CableMove.LASH_TO_LEFT:
			angle = lerpf(deg_to_rad(-70.0), deg_to_rad(70.0), u)
		AttackData.CableMove.STAB:
			r = lerpf(windup_radius, r, sqrt(u))  # shoots out fast, slows at full reach
		AttackData.CableMove.SWEEP:
			angle = lerpf(deg_to_rad(90.0), deg_to_rad(90.0 - 360.0), u)
			height = strike_height * 0.6
	var local := Vector3(sin(angle) * r, height, cos(angle) * r)
	return body.global_transform * local


## Capsule from a few segments back to the tip, so the hit area is the cable.
func _place_hitbox() -> void:
	var points := rope.points
	if points.size() < 2:
		return
	var tip := points[points.size() - 1]
	var back := points[maxi(points.size() - 1 - hit_segments, 0)]
	var capsule := tip_shape.shape as CapsuleShape3D
	var span := tip.distance_to(back)
	capsule.height = maxf(span + capsule.radius * 2.0, capsule.radius * 2.0)
	var along := (tip - back).normalized() if span > 0.001 else Vector3.UP
	# Capsules stand along Y; turn Y onto the cable direction.
	var helper := Vector3.FORWARD if absf(along.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT
	var x := along.cross(helper).normalized()
	var z := x.cross(along)
	tip_hitbox.global_transform = Transform3D(Basis(x, along, z), (tip + back) * 0.5)
