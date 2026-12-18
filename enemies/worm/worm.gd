class_name Worm
extends CharacterBody3D
## The swarm enemy (5.5): small, quick and weak alone. It wanders, surrounds and bites
## together with the other Worms of its WormSwarm. This script wires the parts together and
## holds the tuning values; decisions live in enemies/worm/states/, sharing out (wander spot,
## surround places, whose turn to bite) in the WormSwarm. Hit and Dead can start from any state.

## The bite itself starts (after the dash of the Attack state). For the bite animation.
signal bite_started

## Speeds, HP, bite and senses: enemies/worm/worm_data.tres.
@export var data: EnemyData

@export_group("Alerted")
## Seconds it stands facing the target before the swarm closes in (y, 14 Dec).
@export var alert_time: float = 0.6

@export_group("Surround")
## Closer than this to its place in the ring it stops and faces the target.
@export var place_tolerance: float = 0.4
## While a seen target is out of reach (a ledge), how often (s) it checks for a way again.
@export var reach_check_interval: float = 2.0
## Seconds it walks straight at the target after its place in the ring turned out blocked.
@export var direct_time: float = 1.0

@export_group("Attack")
## Seconds between two bites of the same Worm (y, 14 Dec).
@export var attack_cooldown: float = 1.5
## The longest dash from the ring toward the target before it gives up the bite.
@export var lunge_time: float = 1.5
## How fast it turns toward the target while not walking.
@export var face_speed: float = 10.0
## Height of the attack "!" above the feet, in metres (x, 17 Dec 2026).
@export var tell_height: float = 1.9

@export_group("Retreat")
## Below this share of its HP it runs home, once (y, 14 Dec: 0.3).
@export_range(0.0, 1.0) var retreat_health: float = 0.3
## Seconds it rests at home (y, 14 Dec: 4).
@export var rest_time: float = 4.0
## HP regained per second while resting (y, 14 Dec: 2).
@export var rest_heal_per_second: float = 2.0

@export_group("Hit")
@export var hit_time: float = 0.25
@export var shake_strength: float = 0.05

@export_group("Dead")
## Seconds the dead Worm stays before it leaves the scene (room to tip over, 5.7).
@export var remove_delay: float = 0.8
## The last part of remove_delay in which the model shrinks away.
@export var shrink_time: float = 0.3

@onready var perception: Perception = $Perception
@onready var navigation: EnemyNavigation = $EnemyNavigation
@onready var alarm: EnemyAlarm = $EnemyAlarm
@onready var health: HealthComponent = $HealthComponent
@onready var hurtbox: Hurtbox = $Hurtbox
@onready var hitbox: Hitbox = $AttackHitbox
@onready var hitbox_shape: CollisionShape3D = $AttackHitbox/CollisionShape3D
@onready var state_machine: StateMachine = $StateMachine
@onready var model: Node3D = $WormModel

## The swarm it belongs to: the parent if that is a WormSwarm, else a swarm of its own.
var swarm: WormSwarm
## Seconds until the next bite may start (game time).
var attack_cooldown_left: float = 0.0
## Each Worm runs away only once.
var has_retreated: bool = false
## Place on the shared ring and bite turns around the target (x, 17 Dec 2026).
var combat: CombatMember
## Red glow and "!" from the dash until the bite (x, 17 Dec 2026).
var tell: AttackTell
## Picks light bite or heavy leap and sizes the hitbox for it (AttackPlan, x 18 Dec 2026).
var plan: AttackPlan


func _ready() -> void:
	# Deeper regions get a stronger copy of the data (difficulty curve, x 18 Dec 2026).
	data = RegionDifficulty.data_for(self, data)
	if data != null:
		health.max_hp = data.max_hp()
		health.current_hp = health.max_hp
	# Light bite and heavy leap share the one hitbox; the plan sizes it per attack (x, 18 Dec).
	plan = AttackPlan.new(data, hitbox, hitbox_shape)
	hitbox.set_active(false)
	hurtbox.hit.connect(_on_hurt)
	health.died.connect(_on_died)
	_join_swarm()
	_add_combat_parts()


## Made in code so worm.tscn (y's scene) stays as it is.
func _add_combat_parts() -> void:
	combat = CombatMember.new()
	combat.name = "CombatMember"
	combat.fight_states = [&"Surround", &"Attack", &"Hit"]
	add_child(combat)
	combat.setup(self, state_machine)
	tell = AttackTell.new()
	tell.name = "AttackTell"
	tell.model = model
	tell.head_offset = tell_height
	add_child(tell)


## A lone Worm (no WormSwarm parent) gets a swarm of one, so the states need no special case.
func _join_swarm() -> void:
	swarm = get_parent() as WormSwarm
	if swarm == null:
		swarm = WormSwarm.new()
		swarm.name = "OwnSwarm"
		swarm.top_level = true
		add_child(swarm)
		# Home is where the Worm is once a spawner has moved it into place.
		swarm.set_home.call_deferred(self)
	swarm.join(self)


## Called by the Attack state when the dash ends and the bite begins.
func start_bite() -> void:
	bite_started.emit()


func _physics_process(delta: float) -> void:
	attack_cooldown_left = maxf(attack_cooldown_left - delta, 0.0)


func wander_speed() -> float:
	return data.patrol_speed_scaled() if data else 1.5


func run_speed() -> float:
	return data.chase_speed_scaled() if data else 3.4


## The attack it throws next: the bite, or every third time the heavy leap.
func attack() -> AttackData:
	return plan.current() if plan else null


func target() -> Node3D:
	var t := perception.target
	return t if t != null and is_instance_valid(t) else null


func is_dead() -> bool:
	return health.is_dead()


## True once HP is low enough to run and it has not run before.
func should_retreat() -> bool:
	return not has_retreated and health.current_hp <= health.max_hp * retreat_health


## True if a walk-map path leads to the point (or to the walkable spot under it).
func can_reach(point: Vector3) -> bool:
	if not navigation.is_map_ready():
		return false
	var map := get_world_3d().navigation_map
	var goal := NavigationServer3D.map_get_closest_point(map, point)
	var path := NavigationServer3D.map_get_path(map, global_position, goal, true)
	return not path.is_empty() and path[path.size() - 1].distance_to(goal) <= navigation.arrive_distance


func flat_distance_to(point: Vector3) -> float:
	return Vector2(point.x - global_position.x, point.z - global_position.z).length()


## Turns the body a step toward a point (used while standing; walking turns by itself).
func face(point: Vector3, delta: float) -> void:
	var to := point - global_position
	if Vector2(to.x, to.z).length() < 0.05:
		return
	rotation.y = lerp_angle(rotation.y, atan2(-to.x, -to.z), clampf(face_speed * delta, 0.0, 1.0))


func _on_hurt(from: Hitbox) -> void:
	if health.is_dead():
		return
	# Wind-up armor (x, 18 Dec): mid-bite a hit still hurts but does not cancel the bite.
	if not AttackPlan.staggers(state_machine.get_current_name(), from):
		return
	state_machine.transition_to(&"Hit", {"hitbox": from})


func _on_died() -> void:
	state_machine.transition_to(&"Dead")
