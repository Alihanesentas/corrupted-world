class_name VirusBoss
extends CharacterBody3D
## The Virus, the final boss (9.3). This script only wires the parts together; decisions live
## elsewhere so each can be shown on its own in the demo:
##   states/          what the boss is doing now (flat StateMachine, x 5a)
##   VirusPhases      which fight phase (66 % / 33 % HP, x 2a)
##   VirusHabits      what it learned about the player (weapon, dodge side, x 1a)
##   VirusTactics     what to do next from phase + habits + distance
##   VirusSpawner     the Bugs and glitch zones it puts into the arena
## The arena (9.4) starts and resets the fight and plays the ending.

## The arena said go (start_fight). Dormant listens for it.
signal fight_started
## HP reached zero. The arena plays the final sequence and sends Events.boss_defeated.
signal defeated
## A strike starts (EnemyAnimator plays the Attack clip on it: attack_signal).
signal strike_started

## States in which hits do not build up a stagger.
## States that hit the player: each one waits for a turn on the player's CombatDirector.
const STRIKES: Array[StringName] = [&"Melee", &"Lunge", &"Repulse", &"Glitch"]
const NO_STAGGER: Array[StringName] = [&"Dormant", &"Shift", &"Stagger", &"Dead"]

## HP, speeds, the melee swing and senses: enemies/virus_boss/virus_data.tres.
@export var data: EnemyData
## Special moves' timings and strength: enemies/virus_boss/virus_moves.tres.
@export var moves: VirusMoves
## Starts the fight on its own as soon as the scene runs (test scenes without an arena).
@export var start_awake: bool = false

@export_group("Melee")
## Seconds between the start of two melee swings.
@export var attack_cooldown: float = 1.6
## Swings once the player is within reach × this (the long arm reaches a bit further).
@export var reach_margin: float = 0.9
## How fast it turns toward the player while standing (slower than a Bug: it is heavy).
@export var face_speed: float = 4.0

@onready var perception: Perception = $Perception
@onready var navigation: EnemyNavigation = $EnemyNavigation
@onready var health: HealthComponent = $HealthComponent
@onready var hurtbox: VirusHurtbox = $Hurtbox
@onready var hitbox: Hitbox = $AttackHitbox
@onready var hitbox_shape: CollisionShape3D = $AttackHitbox/CollisionShape3D
@onready var pulse_hitbox: Hitbox = $PulseHitbox
@onready var state_machine: StateMachine = $StateMachine
@onready var phases: VirusPhases = $VirusPhases
@onready var habits: VirusHabits = $VirusHabits
@onready var tactics: VirusTactics = $VirusTactics
@onready var spawner: VirusSpawner = $VirusSpawner
@onready var model: Node3D = $VirusBossModel
@onready var tell: AttackTell = $AttackTell
@onready var ground_tell: VirusGroundTell = $GroundTell

## Where the boss waits before the fight and goes back to on a reset.
var home: Transform3D
var fight_active: bool = false
## Seconds until the next melee swing may start (game time).
var attack_cooldown_left: float = 0.0
## Damage taken since the last stagger (B4a); a stagger comes at moves.poise.
var poise_damage: int = 0
var _telegraph: Tween
var _hp_seen: int = 0
## The player's CombatDirector while the fight runs: the boss and its Bugs share its turns.
var director: CombatDirector


func _ready() -> void:
	home = global_transform
	if data != null:
		health.max_hp = data.max_hp()
		health.current_hp = health.max_hp
		_fit_hitbox(data.attack)
	hitbox.set_active(false)
	pulse_hitbox.set_active(false)
	health.died.connect(_on_died)
	health.damaged.connect(_on_damaged)
	_hp_seen = health.current_hp
	phases.phase_changed.connect(_on_phase_changed)
	state_machine.state_changed.connect(_on_state_changed)
	if start_awake:
		start_fight.call_deferred()


func _physics_process(delta: float) -> void:
	attack_cooldown_left = maxf(attack_cooldown_left - delta, 0.0)


## Called by the arena when the player is locked in.
func start_fight() -> void:
	if fight_active or health.is_dead():
		return
	fight_active = true
	var t := target()
	if t != null:
		habits.watch_player(t)
		director = CombatDirector.of(t)
		if director != null:
			director.one_queue(moves.turn_gap)
	fight_started.emit()


## The player died: back to the start spot with full HP, phase 1, nothing learned (x 7a).
func reset_fight() -> void:
	if health.is_dead():
		return
	fight_active = false
	_end_queue()
	global_transform = home
	velocity = Vector3.ZERO
	health.reset()
	phases.reset()
	habits.reset()
	tactics.reset()
	spawner.clear()
	attack_cooldown_left = 0.0
	poise_damage = 0
	_hp_seen = health.current_hp
	state_machine.transition_to(&"Dormant")


func chase_speed() -> float:
	return data.chase_speed_scaled() if data else 3.0


func melee_attack() -> AttackData:
	return data.attack if data else null


## True when the boss may start an attack now: no Bug is biting and the gap after the last
## attack has run. While it waits, the Bugs may not take the next turn before it.
func may_strike() -> bool:
	if director == null or not is_instance_valid(director):
		return true
	if director.has_turn(self):
		return true
	director.ask_priority(self)
	return director.can_attack(self)


func target() -> Node3D:
	var t := perception.target
	return t if t != null and is_instance_valid(t) else null


## Flat distance to a point, ignoring height.
func flat_distance_to(point: Vector3) -> float:
	return Vector2(point.x - global_position.x, point.z - global_position.z).length()


## Turns the body a step toward a point (the body looks along its -Z).
func face(point: Vector3, delta: float) -> void:
	var to := point - global_position
	if Vector2(to.x, to.z).length() < 0.05:
		return
	rotation.y = lerp_angle(rotation.y, atan2(-to.x, -to.z), clampf(face_speed * delta, 0.0, 1.0))


## Wind-up cue: the model swells over `seconds` and snaps back. An attack (area not empty)
## also shows the red glow and "!" (AttackTell) and its danger area on the floor (B2a):
## VirusGroundTell.SWING, LUNGE or RING. end_telegraph() takes them away when the hit comes.
func telegraph(seconds: float, area: StringName = &"") -> void:
	if _telegraph != null:
		_telegraph.kill()
	model.scale = Vector3.ONE
	_telegraph = create_tween()
	_telegraph.tween_property(model, "scale", Vector3.ONE * moves.telegraph_scale, maxf(seconds, 0.05))
	_telegraph.tween_property(model, "scale", Vector3.ONE, 0.12)
	if area.is_empty():
		return
	tell.start(seconds)
	match area:
		VirusGroundTell.SWING:
			var attack := melee_attack()
			if attack != null:
				ground_tell.show_swing(seconds, attack.reach, attack.width)
		VirusGroundTell.LUNGE:
			ground_tell.show_lunge(seconds, moves.lunge_distance)
		VirusGroundTell.RING:
			ground_tell.show_ring(seconds, pulse_radius())


## How long a wind-up of `seconds` lasts in the current phase: moves.fast_windup_scale
## shorter from moves.fast_phase on, but never under moves.min_windup (B5a). A wind-up that
## is already shorter than that stays as it is.
func windup_time(seconds: float) -> float:
	if phases.phase < moves.fast_phase or seconds <= moves.min_windup:
		return seconds
	return maxf(seconds * moves.fast_windup_scale, moves.min_windup)


## The hit came out (or the move was cut short): the "!" and the floor area go.
func end_telegraph() -> void:
	tell.stop()
	ground_tell.clear()


## Reach of the pulse all around the boss (Repulse, phase shift), in metres.
func pulse_radius() -> float:
	var sphere := pulse_hitbox.get_node("CollisionShape3D").get("shape") as SphereShape3D
	return sphere.radius if sphere != null else 5.0


## A short pulse all around the boss (Repulse, phase shift).
func pulse(damage: int, knockback: float) -> void:
	pulse_hitbox.damage = damage
	pulse_hitbox.knockback = knockback
	pulse_hitbox.set_active(true)
	get_tree().create_timer(moves.pulse_time, false, true).timeout.connect(pulse_hitbox.set_active.bind(false))


## Lunge borrows the swing hitbox with its own damage; restore_swing puts it back.
func set_swing(damage: int, knockback: float) -> void:
	hitbox.damage = damage
	hitbox.knockback = knockback


func restore_swing() -> void:
	_fit_hitbox(melee_attack())


## The swing box runs from the body's front (-Z) out to the attack's reach.
func _fit_hitbox(attack: AttackData) -> void:
	if attack == null:
		return
	hitbox.damage = data.attack_damage()
	hitbox.knockback = attack.knockback
	hitbox.hit_stop = attack.hit_stop
	hitbox.shake = attack.shake
	var box := hitbox_shape.shape as BoxShape3D
	if not box.resource_local_to_scene:
		box = box.duplicate()
		box.resource_local_to_scene = true
		hitbox_shape.shape = box
	box.size = Vector3(attack.width, box.size.y, attack.reach)
	hitbox_shape.position.z = -attack.reach * 0.5


func _on_phase_changed(phase: int) -> void:
	habits.phase = phase
	if fight_active and not health.is_dead():
		state_machine.transition_to(&"Shift")


## Every hit flashes the body (the camera already shakes by the weapon's own shake) and
## builds up poise damage; at moves.poise the boss staggers (B4a). A phase change from the
## same hit wins: VirusPhases heard it first and the boss is already in Shift.
func _on_damaged(current_hp: int, _max_hp: int) -> void:
	var dealt := _hp_seen - current_hp
	_hp_seen = current_hp
	HitFlash.flash(model, moves.hit_flash_color, moves.hit_flash_time)
	if dealt <= 0 or not fight_active or state_machine.get_current_name() in NO_STAGGER:
		return
	poise_damage += dealt
	if poise_damage >= moves.poise:
		poise_damage = 0
		state_machine.transition_to(&"Stagger")


func _on_died() -> void:
	fight_active = false
	_end_queue()
	spawner.clear()
	state_machine.transition_to(&"Dead")


## A strike takes the turn as it starts and gives it back as it ends (Stagger and Shift too).
func _on_state_changed(from: StringName, to: StringName) -> void:
	if director == null or not is_instance_valid(director):
		return
	if to in STRIKES:
		director.try_take_attack(self)
	elif from in STRIKES:
		director.release_attack(self)


func _end_queue() -> void:
	if director != null and is_instance_valid(director):
		director.release_attack(self)
		director.end_queue()
	director = null
