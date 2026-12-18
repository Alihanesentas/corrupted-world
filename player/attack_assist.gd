class_name AttackAssist
extends Area3D
## Soft target lock for the player's hits (x, 17 Dec 2026). The area keeps a list of the
## enemies near the player (body_entered / body_exited, nothing searched per frame). When a
## hit starts, the enemy closest to where the mouse aims (within assist_angle and range)
## becomes the hit's target: the body faces it for the whole hit, and if it stands a little
## too far away the player is pushed in to close the gap. Aiming well away from every enemy
## leaves the hit on the mouse, as before.

@export var player: Player
@export var combat: PlayerCombat
## Off: hits aim at the mouse only and nothing pushes the player in.
@export var enabled: bool = true
## Enemies further than this are not picked, in metres (also the area's radius).
@export var assist_range: float = 5.0
## Enemies further than this from the mouse direction are not picked, in degrees.
@export_range(0.0, 90.0) var assist_angle: float = 40.0
## How much distance counts against angle when picking (0 = angle only).
@export_range(0.0, 2.0) var distance_weight: float = 0.6

@export_group("Gap close")
@export var close_gap: bool = true
## The push stops this far from the target's centre, in metres.
@export var stop_distance: float = 1.3
## Gaps longer than this are only partly closed, in metres.
@export var max_gap: float = 2.5

@export_group("Big targets")
## Enemies in this group (the Virus boss) use the values below (x, 18 Dec 2026: B1a,
## wider assist for the boss, no hard lock). Empty = no special targets.
@export var big_group: StringName = &"boss"
@export var big_range: float = 7.0
@export_range(0.0, 90.0) var big_angle: float = 60.0
## The push stops this far from a big target's centre (its body is wide).
@export var big_stop_distance: float = 2.6

var _near: Array[Node3D] = []
var _target: Node3D
var _until_ms: int = 0


func _ready() -> void:
	var sphere := SphereShape3D.new()
	sphere.radius = maxf(assist_range, big_range)
	var shape := CollisionShape3D.new()
	shape.shape = sphere
	add_child(shape)
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	if combat != null:
		combat.attack_started.connect(_on_attack_started)


## The direction to the current hit's target, or zero when the hit has none.
func locked_direction() -> Vector3:
	if _target == null or Time.get_ticks_msec() > _until_ms or not _is_alive(_target):
		_target = null
		return Vector3.ZERO
	var to := _target.global_position - player.global_position
	to.y = 0.0
	return to.normalized() if to.length_squared() > 0.01 else Vector3.ZERO


func target() -> Node3D:
	return _target if not locked_direction().is_zero_approx() else null


## Best enemy for a hit aimed along `aim` (flat), or null.
func pick(aim: Vector3) -> Node3D:
	var best: Node3D = null
	var best_score := INF
	for enemy in _near:
		if not is_instance_valid(enemy) or not _is_alive(enemy):
			continue
		var to := enemy.global_position - player.global_position
		to.y = 0.0
		var distance := to.length()
		var max_range := range_for(enemy)
		var max_angle := angle_for(enemy)
		if distance > max_range or distance < 0.01:
			continue
		var angle := rad_to_deg(aim.angle_to(to / distance))
		if angle > max_angle:
			continue
		var score := angle / maxf(max_angle, 1.0) + distance_weight * distance / max_range
		if score < best_score:
			best_score = score
			best = enemy
	return best


func _on_attack_started(attack: AttackData) -> void:
	_target = pick(combat.aim_direction_free()) if enabled else null
	if _target == null:
		return
	_until_ms = Time.get_ticks_msec() + int(attack.duration / combat.time_scale * 1000.0)
	if close_gap:
		_push_in()


## A push toward the target that stops at stop_distance: with the player's knockback
## friction a, a start speed of sqrt(2 a d) slides exactly d metres.
func _push_in() -> void:
	var to := _target.global_position - player.global_position
	to.y = 0.0
	var stop := big_stop_distance if _is_big(_target) else stop_distance
	var gap := minf(to.length() - stop, max_gap)
	if gap <= 0.05:
		return
	var speed := sqrt(2.0 * player.knockback_friction * gap)
	player.apply_knockback(to.normalized() * speed)


## Pick range for this enemy, in metres.
func range_for(enemy: Node3D) -> float:
	return big_range if _is_big(enemy) else assist_range


## Pick angle for this enemy, in degrees.
func angle_for(enemy: Node3D) -> float:
	return big_angle if _is_big(enemy) else assist_angle


func _is_big(enemy: Node3D) -> bool:
	return not big_group.is_empty() and enemy.is_in_group(big_group)


func _is_alive(enemy: Node3D) -> bool:
	var health := enemy.get(&"health") as HealthComponent
	return health == null or not health.is_dead()


func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group(&"enemy") and not _near.has(body):
		_near.append(body)


func _on_body_exited(body: Node3D) -> void:
	_near.erase(body)
	if body == _target:
		_target = null
