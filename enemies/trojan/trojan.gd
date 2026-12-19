class_name Trojan
extends CharacterBody3D
## Mechanical ambusher released by the fake file.

@export var data: EnemyData
@export var reveal_time: float = 0.8
@export var attack_cooldown: float = 1.5
@export var hit_time: float = 0.35
@export var collapse_time: float = 0.5
@export var turn_speed: float = 10.0

@onready var navigation: EnemyNavigation = $EnemyNavigation
@onready var perception: Perception = $Perception
@onready var state_machine: StateMachine = $StateMachine
@onready var health: HealthComponent = $HealthComponent
@onready var hurtbox: Hurtbox = $Hurtbox
@onready var hitbox: Hitbox = $AttackHitbox
@onready var tell: AttackTell = $AttackTell
@onready var model: Node3D = $Model
@onready var left: Node3D = $Model/Left
@onready var right: Node3D = $Model/Right
@onready var core: Node3D = $Model/Core
@onready var home: Vector3 = global_position
var cooldown: float = 0.0
var guard_yaw: float = PI / 4.0


func _ready() -> void:
	# Deeper regions get a stronger copy of the data (difficulty curve, x 18 Dec 2026).
	data = RegionDifficulty.data_for(self, data)
	health.max_hp = data.max_hp()
	health.current_hp = health.max_hp
	hitbox.damage = data.attack_damage()
	hitbox.knockback = data.attack.knockback
	hitbox.set_active(false)
	health.died.connect(func() -> void: state_machine.transition_to(&"Dead"))
	hurtbox.hit.connect(_on_hit)
	pose(0.0)


func _physics_process(delta: float) -> void:
	cooldown = maxf(0.0, cooldown - delta)


func _on_hit(source: Hitbox) -> void:
	# Wind-up armor (x, 18 Dec): mid-bite a hit still hurts but neither pushes nor cancels it.
	if not health.is_dead() and AttackPlan.staggers(state_machine.get_current_name(), source):
		navigation.apply_knockback(hurtbox.knockback_from(source))
		state_machine.transition_to(&"Hit")


func face_player(delta: float) -> void:
	if not is_instance_valid(perception.target):
		return
	var offset := perception.target.global_position - global_position
	rotation.y = rotate_toward(rotation.y, atan2(-offset.x, -offset.z), turn_speed * delta)


func tracking() -> bool:
	return is_instance_valid(perception.target) and perception.is_alerted


## Split the floating shard into two armoured jaws around the exposed rotor.
func pose(amount: float) -> void:
	model.position.y = lerpf(1.05, 0.62, amount)
	model.rotation.z = (1.0 - amount) * PI / 4.0
	left.position.x = -lerpf(0.072, 0.39, amount)
	right.position.x = -left.position.x
	left.rotation.z = 0.35 * amount
	right.rotation.z = -left.rotation.z
	left.scale = Vector3.ONE.lerp(Vector3(1.45, 2.45, 2.0), amount)
	right.scale = left.scale
	core.scale = Vector3.ONE * maxf(0.001, amount)
