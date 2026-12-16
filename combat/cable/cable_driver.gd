class_name CableDriver
extends Node
## Swings the data cable for cable hits. Each hit has three phases:
## windup (tip pulled to where the move starts), strike (tip pulled along a
## path at full reach during the active window) and recovery (tip let go, cable
## shrinks back under its own physics, then hooks back onto the hip). The tip
## follows its target softly, so it lags and snaps like a whip. It also keeps
## the cable's hitbox, a capsule round the last stretch of cable, on the tip.

@export var rope: CableRope
@export var combat: PlayerCombat
@export var body: Node3D
## The cable's hitbox and its capsule shape.
@export var tip_hitbox: Hitbox
@export var tip_shape: CollisionShape3D
## Where the tip hangs at rest (on the hip); the cable loops from hand to here.
## Empty = the tip hangs free.
@export var holster: Node3D

@export_group("Feel")
## Cable length when not attacking (hand to hip loop).
@export var rest_length: float = 1.1
## Height of the swing above the feet.
@export var strike_height: float = 1.0
## How far from the body the tip waits during the windup.
@export var windup_radius: float = 1.0
## Seconds for the cable to shrink back after a hit.
@export var retract_time: float = 0.2
## Share of the swing's speed the cable keeps when the tip is let go.
@export_range(0.0, 1.0) var release_keep: float = 0.3
## Cable length as a share of the hand-to-tip gap while striking; more = the
## middle trails behind in a curve.
@export var strike_slack: float = 1.2
## Share of the gap to the target the tip closes per step (1 = rigid path).
@export_range(0.05, 1.0) var windup_follow: float = 0.3
@export_range(0.05, 1.0) var strike_follow: float = 0.55
## Seconds the cable swings free after a hit before it hooks back on the hip.
@export var rehook_delay: float = 0.3
## How softly the tip goes back to the hip.
@export_range(0.05, 1.0) var holster_follow: float = 0.15
## How many segments at the tip the hitbox covers. 7 (x, 17 Dec 2026): a lash also hits
## a target close in front (about 1.8 m), not only at full reach.
@export_range(1, 8) var hit_segments: int = 7

var _attack: AttackData = null
var _t: float = 0.0
## Seconds since the tip was let go.
var _free_time: float = 0.0
## True while the tip hangs on the holster.
var _holstered: bool = false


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
		_t += delta * combat.time_scale
		_drive()
	if not rope.tip_pinned or _holstered:
		_retract(delta)
	if _attack == null:
		_free_time += delta
		if holster and _free_time >= rehook_delay:
			_hold(holster.global_position, holster_follow)
			_holstered = true


func _on_attack_started(attack: AttackData) -> void:
	if attack.cable_move == AttackData.CableMove.NONE:
		if _attack != null:  # a cable hit was cut by a blade hit
			_release()
		_attack = null
		return
	_attack = attack
	_t = 0.0


func _drive() -> void:
	var a := _attack
	if _t < a.active_start:
		_pin_to(_path_point(a, 0.0, windup_radius), windup_follow)
	elif _t < a.active_end:
		var u := (_t - a.active_start) / (a.active_end - a.active_start)
		_pin_to(_path_point(a, u, a.reach), strike_follow)
	else:
		_release()


func _release() -> void:
	if rope.tip_pinned and not _holstered:
		rope.release_tip(release_keep)
	_free_time = 0.0


## Shrinks the cable toward its rest length (fast at first, then gently).
func _retract(delta: float) -> void:
	if rope.length <= rest_length:
		return
	var shrink := (rope.length - rest_length) * minf(delta / retract_time * 3.0, 1.0)
	rope.length = maxf(rope.length - maxf(shrink, 0.01), rest_length)


## Pulls the tip toward target and gives the cable some slack, so it curves.
func _pin_to(target: Vector3, follow: float) -> void:
	_hold(target, follow)
	_holstered = false
	rope.length = rope.points[0].distance_to(target) * strike_slack


## Holds the tip at target without changing the cable's length.
func _hold(target: Vector3, follow: float) -> void:
	rope.tip_pinned = true
	rope.tip_target = target
	rope.tip_stiffness = follow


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
