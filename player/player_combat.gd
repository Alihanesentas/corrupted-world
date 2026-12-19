class_name PlayerCombat
extends Node
## The player's weapons and combo bookkeeping: which weapon sits in each slot,
## the remembered attack press, the combo window and lock, the attack hitboxes
## and where the mouse aims. The Attack state runs the hit itself.
## Slot 0 = left click (attack_light), slot 1 = right click (attack_heavy).

## A hit started: animation and effects listen to this.
signal attack_started(attack: AttackData)

@export var body: Player
## Box in front of the body, for hits that are not cable hits.
@export var hitbox: Hitbox
## The box shape inside the hitbox; resized to each attack's reach and width.
@export var hitbox_shape: CollisionShape3D
## Capsule on the cable tip (moved by CableDriver), for cable hits.
@export var cable_hitbox: Hitbox
## Gives the mouse aim point. Found from the active camera if left empty.
@export var camera_rig: CameraRig
## Soft target lock: turns each hit toward the enemy picked when it started (x, 17 Dec 2026).
@export var assist: AttackAssist
@export var left_weapon: WeaponData
@export var right_weapon: WeaponData

@export_group("Feel")
## Seconds a press is remembered while not attacking (e.g. just before landing).
@export var attack_buffer: float = 0.15
## Seconds after a finisher before a new combo can start.
@export var combo_end_lock: float = 0.3
## Walk speed while attacking, as a share of max_speed.
@export_range(0.0, 1.0) var move_scale: float = 0.3

@export_group("Dodge")
## Seconds after a dodge ends in which the combo still goes on.
@export var dodge_window: float = 0.5
## The first hit after a dodge plays this much faster...
@export var dodge_attack_speed: float = 1.3
## ...and lunges this far forward over dodge_lunge_time seconds.
@export var dodge_lunge_distance: float = 1.5
@export var dodge_lunge_time: float = 0.15

var tracker := ComboTracker.new()
var current: AttackData = null
## Play speed of the current hit (above 1 after a dodge). Everything that
## times a hit (Attack state, cable, trail, effects, animator) scales by it.
var time_scale: float = 1.0
## Multiplies every hit's speed: Clock points and the Pipelining perk (PlayerStatLink sets it).
var attack_speed: float = 1.0

var _press_slot: int = -1
var _press_ms: int = -100000
var _window_end_ms: int = -100000
var _lock_until_ms: int = -100000
var _dodge_bonus_until_ms: int = -100000


func _ready() -> void:
	hitbox.set_active(false)
	cable_hitbox.set_active(false)
	if camera_rig == null:
		_find_camera_rig.call_deferred()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("attack_light"):
		_remember_press(0)
	elif event.is_action_pressed("attack_heavy"):
		_remember_press(1)


func weapon_in(slot: int) -> WeaponData:
	return left_weapon if slot == 0 else right_weapon


## Slot of a fresh press that can start or continue a combo now, else -1.
## Used by Idle, Move and Dodge; does not use the press up. `buffer` is how
## old the press may be (Dodge passes its own length, so a press made at any
## point of the dodge counts).
func wants_attack(buffer: float = -1.0) -> int:
	var now := Time.get_ticks_msec()
	var max_age := attack_buffer if buffer < 0.0 else maxf(buffer, attack_buffer)
	if _press_slot == -1 or now - _press_ms > int(max_age * 1000.0):
		return -1
	if now < _lock_until_ms:
		return -1
	return _press_slot if next_attack_for(_press_slot) != null else -1


## Uses up and returns the remembered press (-1 if none). The Attack state
## calls this every frame, so presses too early in a hit are dropped.
func take_press() -> int:
	var slot := _press_slot
	_press_slot = -1
	return slot


## The hit a press of `slot` would start now (a combo window that ran out starts over).
func next_attack_for(slot: int) -> AttackData:
	if tracker.step > 0 and current == null and Time.get_ticks_msec() > _window_end_ms:
		tracker.reset()
	return tracker.next_attack(weapon_in(slot))


## Starts the next hit for `slot`, sets up the hitbox and returns the attack.
func start_attack(slot: int) -> AttackData:
	var attack := next_attack_for(slot)
	if attack == null:
		return null
	tracker.advance(weapon_in(slot))
	current = attack
	_press_slot = -1
	var after_dodge := Time.get_ticks_msec() <= _dodge_bonus_until_ms
	time_scale = (dodge_attack_speed if after_dodge else 1.0) * attack_speed
	_dodge_bonus_until_ms = -100000  # the bonus is for one hit
	var active := _hitbox_for(attack)
	active.damage = attack.damage
	active.knockback = attack.knockback
	active.hit_stop = attack.hit_stop
	active.shake = attack.shake
	active.arc_degrees = attack.hit_arc
	active.arc_origin = body
	if active == hitbox:
		var box := hitbox_shape.shape as BoxShape3D
		box.size = Vector3(attack.width, box.size.y, attack.reach)
		hitbox_shape.position.z = attack.reach * 0.5  # body faces +Z
	attack_started.emit(attack)
	return attack


## The hit ended normally: open the combo window, or lock if the combo is over.
func finish_attack() -> void:
	var window := current.combo_window if current else 0.0
	current = null
	set_hitbox_active(false)
	var now := Time.get_ticks_msec()
	if tracker.next_attack(left_weapon) == null and tracker.next_attack(right_weapon) == null:
		tracker.reset()
		_lock_until_ms = now + int(combo_end_lock * 1000.0)
	else:
		_window_end_ms = now + int(window * 1000.0)


## The hit was cut short by a dodge. The combo is kept (see note_dodge).
func cancel_attack() -> void:
	current = null
	set_hitbox_active(false)


## A dodge started (`seconds` long). A combo in progress waits for it plus
## dodge_window, and the next hit gets the dodge bonus (faster, lunges).
func note_dodge(seconds: float) -> void:
	var until := Time.get_ticks_msec() + int((seconds + dodge_window) * 1000.0)
	_dodge_bonus_until_ms = until
	if tracker.step > 0:
		_window_end_ms = maxi(_window_end_ms, until)


## True while the current hit is a dodge-bonus hit.
func is_dodge_attack() -> bool:
	return current != null and time_scale > 1.0


## Switches the current hit's hitbox; off switches both.
func set_hitbox_active(on: bool) -> void:
	for box: Hitbox in [hitbox, cable_hitbox]:
		var want := on and current != null and box == _hitbox_for(current)
		if box.is_active() != want:
			box.set_active(want)


func _hitbox_for(attack: AttackData) -> Hitbox:
	return cable_hitbox if attack.cable_move != AttackData.CableMove.NONE else hitbox


## Where a hit aims: at the hit's locked target if the assist picked one, else the mouse.
func aim_direction() -> Vector3:
	if assist != null:
		var locked := assist.locked_direction()
		if not locked.is_zero_approx():
			return locked
	return aim_direction_free()


## Flat direction from the body to the mouse aim; the facing if there is no aim.
func aim_direction_free() -> Vector3:
	if camera_rig:
		var to_aim := camera_rig.aim_point - body.global_position
		to_aim.y = 0.0
		if to_aim.length_squared() > 0.01:
			return to_aim.normalized()
	return body.forward()


func _remember_press(slot: int) -> void:
	_press_slot = slot
	_press_ms = Time.get_ticks_msec()


func _find_camera_rig() -> void:
	var node: Node = get_viewport().get_camera_3d()
	while node and not node is CameraRig:
		node = node.get_parent()
	camera_rig = node as CameraRig
