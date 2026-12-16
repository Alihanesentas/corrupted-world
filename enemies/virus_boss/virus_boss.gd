class_name VirusBoss
extends CharacterBody3D
## The Virus, the final boss (9.3). This script only wires the parts together and holds the
## tuning values. Decisions live in the states (enemies/virus_boss/states/), the fight phase
## in VirusPhases. The arena (9.4) starts and resets the fight and plays the ending.

## The arena said go (start_fight). Dormant listens for it.
signal fight_started
## HP reached zero. The arena plays the final sequence and sends Events.boss_defeated.
signal defeated

## HP, speeds, the melee swing and senses: enemies/virus_boss/virus_data.tres.
@export var data: EnemyData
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
@onready var hurtbox: Hurtbox = $Hurtbox
@onready var hitbox: Hitbox = $AttackHitbox
@onready var hitbox_shape: CollisionShape3D = $AttackHitbox/CollisionShape3D
@onready var state_machine: StateMachine = $StateMachine
@onready var phases: VirusPhases = $VirusPhases
@onready var model: Node3D = $VirusBossModel

## Where the boss waits before the fight and goes back to on a reset.
var home: Transform3D
var fight_active: bool = false
## Seconds until the next melee swing may start (game time).
var attack_cooldown_left: float = 0.0


func _ready() -> void:
	home = global_transform
	if data != null:
		health.max_hp = data.max_hp()
		health.current_hp = health.max_hp
		_fit_hitbox(data.attack)
	hitbox.set_active(false)
	health.died.connect(_on_died)
	if start_awake:
		start_fight.call_deferred()


func _physics_process(delta: float) -> void:
	attack_cooldown_left = maxf(attack_cooldown_left - delta, 0.0)


## Called by the arena when the player is locked in.
func start_fight() -> void:
	if fight_active or health.is_dead():
		return
	fight_active = true
	fight_started.emit()


## The player died: back to the start spot with full HP, phase 1, waiting (x: 7a).
func reset_fight() -> void:
	if health.is_dead():
		return
	fight_active = false
	global_transform = home
	velocity = Vector3.ZERO
	health.reset()
	phases.reset()
	attack_cooldown_left = 0.0
	state_machine.transition_to(&"Dormant")


func chase_speed() -> float:
	return data.chase_speed_scaled() if data else 3.0


func melee_attack() -> AttackData:
	return data.attack if data else null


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


## The swing box runs from the body's front (-Z) out to the attack's reach.
func _fit_hitbox(attack: AttackData) -> void:
	if attack == null:
		return
	hitbox.damage = data.attack_damage()
	hitbox.knockback = attack.knockback
	hitbox.hit_stop = attack.hit_stop
	hitbox.shake = attack.shake
	var box := hitbox_shape.shape.duplicate() as BoxShape3D
	hitbox_shape.shape = box
	box.size = Vector3(attack.width, box.size.y, attack.reach)
	hitbox_shape.position.z = -attack.reach * 0.5


func _on_died() -> void:
	fight_active = false
	state_machine.transition_to(&"Dead")
