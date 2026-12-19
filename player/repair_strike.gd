class_name RepairStrike
extends Node3D
## Repair strike (4.6, x 19 Dec 2026): the repair key (F) winds up for windup_time, then
## lands one slow, heavy blow. Decisions: a separate move with its own cooldown, open from
## the start; twice the damage of the strongest first hit of the two equipped weapons (grown
## by Power, like every player hit) and a hard push; a glyph ring in the region's colour.
## Kill -9 (skill 5) stays the finisher: level 5, 25 s, ends a weak enemy outright.
##
## At a broken terminal the blow opens it instead, like [E] would (the terminal's own
## Interactable is used, so its shell, a system event's console or the Network PC's booted
## shell open the usual way, and a repaired one stays shut). That costs no cooldown.
##
## The windup only runs from Idle or Move and stops if the player leaves them (dodge, attack,
## takedown, death): then no cooldown is spent. While winding up the player walks slowly.
## Targets: like Kill -9, a physics query on the hurtbox layer, the nearest enemy hurtbox in
## the front cone; the tiny top_level Hitbox is put on it and switched on once, so damage,
## knockback, hitstop, shake and Events.hit_landed go the usual Hitbox -> Hurtbox way.
## A blow that hits nothing costs only miss_cooldown, so a whiff is not punished for 8 s.

## The windup started (the player pressed F and may strike).
signal wound_up
## The blow landed. `target` is the hurtbox hit, or null for a whiff or a terminal.
signal struck(target: Hurtbox)
## The blow opened a terminal (its Interactable).
signal terminal_opened(interactable: Interactable)
## The cooldown ran out: F works again.
signal ready_again

@export var player: Player
@export var combat: PlayerCombat
@export var state_machine: StateMachine

@export_group("Timing")
## Game seconds from the press to the blow.
@export var windup_time: float = 0.6
## Game seconds after a blow that hit an enemy before F works again.
@export var cooldown: float = 8.0
## Cooldown after a blow that hit nothing.
@export var miss_cooldown: float = 1.0
## The player's walking speed while winding up, as a share of max_speed.
@export_range(0.0, 1.0) var windup_speed: float = 0.2

@export_group("Hit")
## Damage = this × the strongest first hit of the two equipped weapons, then Power.
@export var damage_multiplier: float = 2.0
## Used when no weapon is equipped.
@export var fallback_damage: int = 20
@export var knockback: float = 9.0
@export_range(0.0, 0.3) var hit_stop: float = 0.1
@export_range(0.0, 1.0) var shake: float = 0.45
## Flat distance to an enemy's hurtbox, in metres.
@export var reach: float = 2.6
## Front cone the target must be in, degrees wide in total.
@export var cone_degrees: float = 120.0
## Physics layer of hurtboxes (7).
@export_range(1, 32) var hurtbox_layer: int = 7
## How long the hitbox stays on (game seconds).
@export var active_time: float = 0.1

@export_group("Terminal")
## Flat distance to a terminal's Interactable, in metres.
@export var terminal_reach: float = 2.5
## Physics layer of Interactables (8).
@export_range(1, 32) var interactable_layer: int = 8

@export_group("Look")
## Ring colour outside every region (the hub's grey, art-direction.md).
@export var hub_color: Color = Color("A8ADB0")
## A region light counts as "here" within this flat distance of its region's centre.
@export var region_radius: float = 26.0
@export var wave_radius: float = 3.2
@export var wave_time: float = 0.35

const STRIKE_STATES: Array[StringName] = [&"Idle", &"Move"]

var _hitbox: Hitbox
var _winding: bool = false
var _wind_left: float = 0.0
var _cooldown_left: float = 0.0
var _saved_speed: float = 0.0
var _charge: Shockwave


func _ready() -> void:
	_hitbox = Hitbox.new()
	_hitbox.name = &"Hitbox"
	_hitbox.collision_layer = 1 << 4  # player_hitbox (5)
	_hitbox.collision_mask = 0
	_hitbox.top_level = true
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.1
	shape.shape = sphere
	_hitbox.add_child(shape)
	add_child(_hitbox)
	if state_machine:
		state_machine.state_changed.connect(_on_state_changed)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"repair"):
		try_start()


func _physics_process(delta: float) -> void:
	if _cooldown_left > 0.0:
		_cooldown_left -= delta
		if _cooldown_left <= 0.0:
			_cooldown_left = 0.0
			ready_again.emit()
	if _winding:
		_wind_left -= delta
		if _wind_left <= 0.0:
			_strike()


## Starts the windup if F may be used now. false = refused (cooldown, wrong state, busy).
func try_start() -> bool:
	if not can_start():
		return false
	_winding = true
	_wind_left = windup_time
	_saved_speed = player.max_speed
	player.max_speed = _saved_speed * windup_speed
	_show_charge()
	wound_up.emit()
	return true


func can_start() -> bool:
	if _winding or _cooldown_left > 0.0 or player == null:
		return false
	return state_machine == null or state_machine.get_current_name() in STRIKE_STATES


func is_winding() -> bool:
	return _winding


func cooldown_left() -> float:
	return _cooldown_left


## Damage of the next blow, before the target's own armour.
func strike_damage() -> int:
	var best := 0
	if combat:
		for slot in 2:
			var weapon := combat.weapon_in(slot)
			if weapon and not weapon.chain.is_empty() and weapon.chain[0]:
				best = maxi(best, weapon.chain[0].damage)
	var base := roundi(best * damage_multiplier) if best > 0 else fallback_damage
	return Progression.stats.scale_damage(base) if Progression.stats else base


## Stops a windup without a blow; no cooldown is spent.
func cancel() -> void:
	if not _winding:
		return
	_winding = false
	_restore_speed()
	if is_instance_valid(_charge):
		_charge.queue_free()


func _strike() -> void:
	_winding = false
	_restore_speed()
	var terminal := find_terminal()
	if terminal:
		_face(terminal.global_position)
		_wave(player.global_position)
		terminal.interact(player)
		terminal_opened.emit(terminal)
		struck.emit(null)
		return
	var target := find_target()
	if target == null:
		_cooldown_left = miss_cooldown
		_wave(player.global_position)
		struck.emit(null)
		return
	_face(target.global_position)
	_hitbox.damage = strike_damage()
	_hitbox.knockback = knockback
	_hitbox.hit_stop = hit_stop
	_hitbox.shake = shake
	_hitbox.global_position = target.global_position
	_pulse()
	_cooldown_left = cooldown
	_wave(target.global_position)
	struck.emit(target)


## The nearest enemy hurtbox in the front cone within reach, or null.
func find_target() -> Hurtbox:
	var best: Hurtbox = null
	var best_dist := INF
	for result in _query(reach + 1.0, hurtbox_layer):
		var hurtbox := result.collider as Hurtbox
		if hurtbox == null or hurtbox.health == null or hurtbox.health.is_dead():
			continue
		if hurtbox.owner == player or player.is_ancestor_of(hurtbox):
			continue
		var dist := _flat_distance(hurtbox.global_position)
		if dist <= reach and dist < best_dist and _in_front(hurtbox.global_position):
			best_dist = dist
			best = hurtbox
	return best


## The nearest enabled terminal Interactable in the front cone within terminal_reach: the
## Interactable of a RepairTerminal (Network's PC case included) or of a system event's
## EventConsole. Doors, pickups and NPCs are left alone.
func find_terminal() -> Interactable:
	var best: Interactable = null
	var best_dist := INF
	for result in _query(terminal_reach + 1.0, interactable_layer):
		var area := result.collider as Interactable
		if area == null or not area.enabled or not _is_terminal(area):
			continue
		var dist := _flat_distance(area.global_position)
		if dist <= terminal_reach and dist < best_dist and _in_front(area.global_position):
			best_dist = dist
			best = area
	return best


## The region colour of where `point` is: the calm colour of the nearest RegionLight whose
## region centre is within region_radius, else the hub's grey.
func region_color(point: Vector3) -> Color:
	var color := hub_color
	var best := region_radius
	for light in get_tree().get_nodes_in_group(RegionLight.GROUP):
		var region := light as RegionLight
		var centre := region.global_position
		var dist := Vector2(point.x - centre.x, point.z - centre.z).length()
		if dist < best:
			best = dist
			color = region.calm_color
	return color


func _is_terminal(area: Interactable) -> bool:
	var parent := area.get_parent()
	if parent is EventConsole:
		return true
	if parent == null:
		return false
	for sibling in parent.get_children():
		if sibling is RepairTerminal and (sibling as RepairTerminal).interactable == area:
			return true
	return false


func _query(radius: float, layer: int) -> Array[Dictionary]:
	var sphere := SphereShape3D.new()
	sphere.radius = radius
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = sphere
	query.transform = Transform3D(Basis.IDENTITY, player.global_position + Vector3.UP * 0.9)
	query.collision_mask = 1 << (layer - 1)
	query.collide_with_areas = true
	query.collide_with_bodies = false
	return player.get_world_3d().direct_space_state.intersect_shape(query, 32)


func _flat_distance(point: Vector3) -> float:
	return Vector2(point.x - player.global_position.x, point.z - player.global_position.z).length()


func _in_front(point: Vector3) -> bool:
	var facing := combat.aim_direction_free() if combat else player.forward()
	facing.y = 0.0
	var to := point - player.global_position
	to.y = 0.0
	if to.length_squared() < 0.0001 or facing.length_squared() < 0.0001:
		return true
	return rad_to_deg(facing.angle_to(to)) <= cone_degrees * 0.5


func _face(point: Vector3) -> void:
	var aim := point - player.global_position
	aim.y = 0.0
	if aim.length_squared() > 0.0001:
		player.face_now(aim.normalized())


func _pulse() -> void:
	_hitbox.set_active(true)
	await get_tree().create_timer(active_time, false, true).timeout
	_hitbox.set_active(false)


## Puts the speed back; a stat change during the windup (PlayerStatLink) wins.
func _restore_speed() -> void:
	if is_equal_approx(player.max_speed, _saved_speed * windup_speed):
		player.max_speed = _saved_speed


func _on_state_changed(_from: StringName, to: StringName) -> void:
	if _winding and not to in STRIKE_STATES:
		cancel()


## A small ring that grows around the player's feet over the windup.
func _show_charge() -> void:
	_charge = Shockwave.new()
	_charge.radius = 1.0
	_charge.grow_time = windup_time
	_charge.color = region_color(player.global_position)
	player.add_child(_charge)
	_charge.position = Vector3.UP * 0.05


## The glyph ring on the floor where the blow lands, in the region's colour.
func _wave(point: Vector3) -> void:
	var ring := Shockwave.new()
	ring.radius = wave_radius
	ring.grow_time = wave_time
	ring.color = region_color(point)
	var parent := get_tree().current_scene if get_tree().current_scene else player.get_parent()
	parent.add_child(ring)
	ring.global_position = Vector3(point.x, player.global_position.y + 0.05, point.z)
