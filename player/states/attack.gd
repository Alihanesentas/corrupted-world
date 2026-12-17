extends PlayerState
## One hit of a combo. Slow walk, the body turns to the mouse, the hitbox is on
## only in the attack's active window. A press after active_start queues the
## next hit, which starts when this one ends. Only dodge cuts a hit short.
## enter() data: {"slot": 0 or 1}.

var _attack: AttackData
var _t: float = 0.0
## Seconds of dodge lunge left (only for the hit right after a dodge).
var _lunge_left: float = 0.0
var _queued_slot: int = -1
## The clip's travel already bounced off an enemy in this hit.
var _bounced: bool = false

## Push-back, in m/s, when a hit's own travel (dash, spin) runs into an enemy: a small
## bounce off the body instead of grinding into it (x, 16 Dec 2026: "only a little").
@export var bounce_speed: float = 2.5


func enter(_previous: StringName, data: Dictionary) -> void:
	_begin(data.get("slot", 0))


func exit() -> void:
	player.combat.set_hitbox_active(false)


func physics_update(delta: float) -> void:
	if _attack == null:  # nothing to start (empty slot, combo over)
		_leave()
		return
	if player.can_dodge():
		player.combat.cancel_attack()
		request(&"Dodge")
		return
	_t += delta * player.combat.time_scale
	_move(delta)
	player.combat.set_hitbox_active(_attack.is_active_at(_t))
	_read_press()
	if _t < _attack.duration:
		return
	if _queued_slot != -1 and player.combat.next_attack_for(_queued_slot) != null:
		_begin(_queued_slot)
		return
	player.combat.finish_attack()
	_leave()


func _begin(slot: int) -> void:
	_attack = player.combat.start_attack(slot)
	_t = 0.0
	_queued_slot = -1
	player.face_now(player.combat.aim_direction())
	player.root_motion.clear()
	_bounced = false
	_lunge_left = player.combat.dodge_lunge_time if player.combat.is_dodge_attack() else 0.0


## Slow walk with WASD while still turning toward the mouse, plus the clip's
## own travel (root motion: a dash really carries the body forward).
func _move(delta: float) -> void:
	var combat := player.combat
	player.accelerate(player.input_direction() * combat.move_scale, delta)
	player.face(combat.aim_direction(), delta)
	player.apply_gravity(delta)
	var travel := player.root_motion.take_velocity(delta)
	if _lunge_left > 0.0:  # dodge attack: burst forward at the start
		_lunge_left -= delta
		travel += player.forward() * (combat.dodge_lunge_distance / combat.dodge_lunge_time)
	# Travel is this frame's only, not kept as speed. Put the walking speed back as it was
	# instead of subtracting the travel: a collision zeroes the travel, and subtracting it
	# afterwards left a big backward speed (the player flew back after a combo).
	var walk := player.velocity
	player.velocity += travel
	player.move()
	walk.y = player.velocity.y  # gravity and floor stay as move() left them
	player.velocity = walk
	_bounce_off_enemy(travel)


## A hit that travels into an enemy pushes the player back a little, once per hit.
func _bounce_off_enemy(travel: Vector3) -> void:
	if _bounced or travel.length_squared() < 0.01:
		return
	for i in player.get_slide_collision_count():
		var body := player.get_slide_collision(i).get_collider() as Node
		if body and body.is_in_group(&"enemy"):
			_bounced = true
			player.apply_knockback(-travel.normalized() * bounce_speed)
			return


## Presses before active_start are dropped, so mashing does not run the combo.
func _read_press() -> void:
	var slot := player.combat.take_press()
	if slot != -1 and _t >= _attack.active_start:
		_queued_slot = slot


func _leave() -> void:
	if not player.is_on_floor():
		request(&"Fall")
	else:
		request(&"Move" if player.input_direction() != Vector3.ZERO else &"Idle")
