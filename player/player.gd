class_name Player
extends CharacterBody3D
## The player's body: movement settings and the helpers its states use
## (player/states/). It does not decide anything itself; the StateMachine's
## active state calls these helpers every physics frame.
## Layer: player (2). Mask: world (1), enemy (3), npc (4), physics_prop (9).

## States a hit may interrupt with the Hurt flinch (x, 18 Dec 2026). Dodge keeps its i-frames,
## Takedown and Dead are never cut, Jump and Fall keep their air control.
const FLINCH_FROM: Array[StringName] = [&"Idle", &"Move", &"Attack"]

## A dodge started (perks: Overclock).
signal dodged

@export_group("Ground")
## Top speed in m/s (docs/level-metrics.md).
@export var max_speed: float = 4.5
## Seconds from standing to top speed.
@export var accel_time: float = 0.18
## Seconds from top speed to standing when the stick is let go.
@export var decel_time: float = 0.14
## Turn speed toward the movement direction (higher = snappier).
@export var turn_speed: float = 10.0

@export_group("Air")
## Jump apex in metres (docs/level-metrics.md).
@export var jump_height: float = 1.2
@export var gravity: float = 19.6
## Share of ground acceleration available in the air.
@export_range(0.0, 1.0) var air_control: float = 0.6
## Vertical speed kept when jump is released early (short hop).
@export_range(0.0, 1.0) var jump_cut: float = 0.45
## Seconds after leaving a ledge during which a jump still works.
@export var coyote_time: float = 0.1
## Seconds a jump press is remembered before landing.
@export var jump_buffer: float = 0.12

@export_group("Dodge")
## Ground distance covered by one dodge in metres (docs/level-metrics.md).
@export var dodge_distance: float = 4.0
## Seconds the dodge lasts; speed = distance / duration.
@export var dodge_duration: float = 0.35
## I-frames from the start of the dodge; the tail end stays hittable.
@export var dodge_iframes: float = 0.25
## Seconds from the start of one dodge until the next is allowed (A2, x 18 Dec 2026: 0.6 -> 0.4).
@export var dodge_cooldown: float = 0.4
## Seconds a dodge press is remembered (e.g. pressed just before landing).
@export var dodge_buffer: float = 0.1

@export_group("Knockback")
## Share of a hitbox's knockback the player takes (enemies take all of it).
@export_range(0.0, 2.0) var knockback_scale: float = 0.8
## m/s² a knockback slows down by; kept apart from walking so states cannot cancel it.
@export var knockback_friction: float = 18.0

@onready var health: HealthComponent = $HealthComponent
@onready var hurtbox: Hurtbox = $Hurtbox
@onready var state_machine: StateMachine = $StateMachine
@onready var combat: PlayerCombat = $PlayerCombat
@onready var root_motion: RootMotion = $RootMotion
@onready var takedown: PlayerTakedown = $PlayerTakedown

var _last_on_floor_ms: int = -100000
var _jump_pressed_ms: int = -100000
var _dodge_pressed_ms: int = -100000
var _last_dodge_ms: int = -100000
## One dodge per stay in the air; touching the floor gives it back.
var _air_dodge_used: bool = false
## Flat push from the last hits, added on top of the states' velocity in move().
var _knockback := Vector3.ZERO


func _ready() -> void:
	floor_max_angle = deg_to_rad(40.0)
	floor_snap_length = 0.3
	hurtbox.hit.connect(_on_hurt)


func _unhandled_input(event: InputEvent) -> void:
	# Remembered here, not in a state, so a press during a fall still counts on landing.
	if event.is_action_pressed("jump"):
		_jump_pressed_ms = Time.get_ticks_msec()
	elif event.is_action_pressed("dodge"):
		_dodge_pressed_ms = Time.get_ticks_msec()


## Speed needed to reach jump_height: v = sqrt(2 g h).
func jump_velocity() -> float:
	return sqrt(2.0 * gravity * jump_height)


## WASD as a flat world direction, relative to the camera's yaw (W = up on screen).
func input_direction() -> Vector3:
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var dir := Vector3(input.x, 0.0, input.y)
	var cam := get_viewport().get_camera_3d()
	if cam:
		dir = dir.rotated(Vector3.UP, cam.global_rotation.y)
	return dir.limit_length(1.0)


## Moves horizontal velocity toward dir * max_speed. control < 1 in the air.
func accelerate(dir: Vector3, delta: float, control: float = 1.0) -> void:
	var target := dir * max_speed
	var rate := max_speed / (accel_time if dir != Vector3.ZERO else decel_time)
	var flat := Vector2(velocity.x, velocity.z).move_toward(Vector2(target.x, target.z), rate * control * delta)
	velocity.x = flat.x
	velocity.z = flat.y


func apply_gravity(delta: float) -> void:
	velocity.y -= gravity * delta


## Turns the body smoothly toward dir (models face +Z).
func face(dir: Vector3, delta: float) -> void:
	if dir.length_squared() < 0.0001:
		return
	var yaw := atan2(dir.x, dir.z)
	rotation.y = lerp_angle(rotation.y, yaw, 1.0 - exp(-turn_speed * delta))


## move_and_slide plus the floor timer used for coyote time. The knockback rides
## along for this move only, so the states keep steering their own velocity.
func move() -> void:
	if _knockback == Vector3.ZERO:
		move_and_slide()
	else:
		var own := velocity
		velocity += _knockback
		move_and_slide()
		velocity.x = own.x  # vertical keeps the slide result (landing)
		velocity.z = own.z
		if is_on_wall():  # a wall eats the part of the push that goes into it
			var n := get_wall_normal()
			_knockback -= n * minf(_knockback.dot(n), 0.0)
		_knockback = _knockback.move_toward(Vector3.ZERO, knockback_friction * get_physics_process_delta_time())
	if is_on_floor():
		_last_on_floor_ms = Time.get_ticks_msec()
		_air_dodge_used = false


func jump_buffered() -> bool:
	return Time.get_ticks_msec() - _jump_pressed_ms <= int(jump_buffer * 1000.0)


func in_coyote_time() -> bool:
	return Time.get_ticks_msec() - _last_on_floor_ms <= int(coyote_time * 1000.0)


## Starts a jump and uses up the buffered press so it cannot fire twice.
func start_jump() -> void:
	velocity.y = jump_velocity()
	_jump_pressed_ms = -100000
	_last_on_floor_ms = -100000


## True when a dodge press is buffered, the cooldown is over and we stand on the
## floor or still have the one air dodge.
func can_dodge() -> bool:
	var now := Time.get_ticks_msec()
	return (is_on_floor() or not _air_dodge_used) \
		and now - _dodge_pressed_ms <= int(dodge_buffer * 1000.0) \
		and now - _last_dodge_ms >= int(dodge_cooldown * 1000.0)


## Uses up the buffered press, starts the cooldown and the i-frames.
func start_dodge() -> void:
	dodged.emit()
	_dodge_pressed_ms = -100000
	_last_dodge_ms = Time.get_ticks_msec()
	if not is_on_floor():
		_air_dodge_used = true
	health.make_invulnerable(dodge_iframes)


## Adds a flat push (hits; 4.7).
func apply_knockback(impulse: Vector3) -> void:
	_knockback += Vector3(impulse.x, 0.0, impulse.z)


func clear_knockback() -> void:
	_knockback = Vector3.ZERO


func _on_hurt(hitbox: Hitbox) -> void:
	apply_knockback(hurtbox.knockback_from(hitbox) * knockback_scale)
	# Flinch (x, 18 Dec 2026): a hit on the ground stops the player for a moment.
	if state_machine.get_current_name() in FLINCH_FROM and is_on_floor():
		state_machine.transition_to(&"Hurt")


## Turns the body to dir at once (dodge, attack start).
func face_now(dir: Vector3) -> void:
	if dir.length_squared() > 0.0001:
		rotation.y = atan2(dir.x, dir.z)


## The way the body faces, flat (models face +Z).
func forward() -> Vector3:
	return Vector3(sin(rotation.y), 0.0, cos(rotation.y))
