class_name Bug
extends CharacterBody3D
## The first real enemy (5.4): patrols, investigates sounds, chases and bites the player.
## This script only wires the parts together and holds the tuning values; every decision
## lives in the states under enemies/bug/states/. Hit and Dead can start from any state,
## so they are switched here, where the hurtbox and health signals arrive.

## Speeds, HP, bite and senses. Bug's own values: enemies/bug/bug_data.tres.
@export var data: EnemyData
## Points walked in order, then from the start again (Marker3D in the level).
## Empty: the Bug guards the spot it started on.
@export var patrol_points: Array[Node3D] = []

@export_group("Patrol")
## Seconds the Bug stands at each patrol point.
@export var patrol_wait: float = 1.0

@export_group("Investigate")
## Suspicion (0..1) at which a half-seen target is worth a look (y, 14 Dec).
@export_range(0.0, 1.0) var investigate_suspicion: float = 0.5
## Seconds spent looking around at the spot (y, 14 Dec).
@export var look_time: float = 3.0
## How far it turns left and right while looking around, in degrees.
@export var look_angle_deg: float = 60.0

@export_group("Chase")
## While a noticed target stands where the Bug cannot walk (a ledge) and the Bug is back on
## its route, it checks this often (seconds) whether a way has opened (y, 14 Dec).
@export var reach_check_interval: float = 2.0

@export_group("Attack")
## Seconds between the start of two bites (y, 14 Dec; 1.2 -> 0.9, x 18 Dec: more pressure).
@export var attack_cooldown: float = 0.9
## Speed while circling on the ring near its place (x, 17 Dec 2026); far away it runs.
@export var circle_speed: float = 2.2
## Closer than this to its ring place it circles instead of running.
@export var circle_distance: float = 1.5
## Height of the attack "!" above the feet, in metres.
@export var tell_height: float = 2.5
## How fast it turns toward the target while not walking.
@export var face_speed: float = 8.0

@export_group("Hit")
## Seconds of the hit reaction before it chases.
@export var hit_time: float = 0.35
## How far the model shakes sideways on a hit, in metres.
@export var shake_strength: float = 0.08

@export_group("Dead")
## Seconds the dead Bug stays before it leaves the scene (room for the TurnOff clip, 5.7).
@export var remove_delay: float = 1.3
## The last part of remove_delay in which the model shrinks away.
@export var shrink_time: float = 0.3

@onready var perception: Perception = $Perception
@onready var navigation: EnemyNavigation = $EnemyNavigation
## Warns nearby enemies when this one starts a chase, and hears their warnings (5.3).
@onready var alarm: EnemyAlarm = $EnemyAlarm
@onready var health: HealthComponent = $HealthComponent
@onready var hurtbox: Hurtbox = $Hurtbox
@onready var hitbox: Hitbox = $AttackHitbox
@onready var hitbox_shape: CollisionShape3D = $AttackHitbox/CollisionShape3D
@onready var state_machine: StateMachine = $StateMachine
@onready var model: Node3D = $BugModel

## Where the Bug started: its guard spot when it has no patrol points.
var home: Vector3
var _home_known: bool = false
var patrol_index: int = 0
## Seconds until the next bite may start (game time, so it follows Engine.time_scale).
var attack_cooldown_left: float = 0.0
## Place on the shared ring and bite turns around the target (x, 17 Dec 2026).
var combat: CombatMember
## Red glow and "!" during the bite's wind-up (x, 17 Dec 2026).
var tell: AttackTell
## Picks light bite or heavy lunge and sizes the hitbox for it (AttackPlan, x 18 Dec 2026).
var plan: AttackPlan


func _ready() -> void:
	# Deferred: a spawner usually adds the Bug first and moves it into place right after.
	_remember_home.call_deferred()
	# Deeper regions get a stronger copy of the data (difficulty curve, x 18 Dec 2026).
	data = RegionDifficulty.data_for(self, data)
	if data != null:
		health.max_hp = data.max_hp()
		health.current_hp = health.max_hp
	# Light bite and heavy lunge share the one hitbox; the plan sizes it per attack (x, 18 Dec).
	plan = AttackPlan.new(data, hitbox, hitbox_shape)
	hitbox.set_active(false)
	_add_combat_parts()
	hurtbox.hit.connect(_on_hurt)
	health.died.connect(_on_died)


## Made in code so bug.tscn (y's scene) stays as it is.
func _add_combat_parts() -> void:
	combat = CombatMember.new()
	combat.name = "CombatMember"
	add_child(combat)
	combat.setup(self, state_machine)
	tell = AttackTell.new()
	tell.name = "AttackTell"
	tell.model = model
	tell.head_offset = tell_height
	add_child(tell)


func _remember_home() -> void:
	if not _home_known:
		home = global_position
		_home_known = true


func _physics_process(delta: float) -> void:
	attack_cooldown_left = maxf(attack_cooldown_left - delta, 0.0)


func patrol_speed() -> float:
	return data.patrol_speed_scaled() if data else 1.8


func chase_speed() -> float:
	return data.chase_speed_scaled() if data else 3.8


## The attack it throws next: the bite, or every third time the heavy lunge.
func attack() -> AttackData:
	return plan.current() if plan else null


func target() -> Node3D:
	var t := perception.target
	return t if t != null and is_instance_valid(t) else null


## Where the Bug patrols to next.
func patrol_target() -> Vector3:
	if patrol_points.is_empty():
		_remember_home()  # the state machine can start before the deferred call
		return home
	return patrol_points[patrol_index % patrol_points.size()].global_position


func advance_patrol() -> void:
	if not patrol_points.is_empty():
		patrol_index = (patrol_index + 1) % patrol_points.size()


## Picks the patrol point closest to the Bug, to go back to after a chase.
func pick_nearest_patrol_point() -> void:
	var best := INF
	for i in patrol_points.size():
		var d := global_position.distance_squared_to(patrol_points[i].global_position)
		if d < best:
			best = d
			patrol_index = i


## True if a walk-map path leads to the point (or to the walkable spot under it).
## Asks the navigation server directly, so nothing starts walking.
func can_reach(point: Vector3) -> bool:
	if not navigation.is_map_ready():
		return false
	var map := get_world_3d().navigation_map
	var goal := NavigationServer3D.map_get_closest_point(map, point)
	var path := NavigationServer3D.map_get_path(map, global_position, goal, true)
	return not path.is_empty() and path[path.size() - 1].distance_to(goal) <= navigation.arrive_distance


## Flat distance to a point, ignoring height.
func flat_distance_to(point: Vector3) -> float:
	return Vector2(point.x - global_position.x, point.z - global_position.z).length()


## Turns the body a step toward a point (used while standing; walking turns by itself).
func face(point: Vector3, delta: float) -> void:
	var to := point - global_position
	if Vector2(to.x, to.z).length() < 0.05:
		return
	turn_to_yaw(atan2(-to.x, -to.z), delta)


func turn_to_yaw(yaw: float, delta: float) -> void:
	rotation.y = lerp_angle(rotation.y, yaw, clampf(face_speed * delta, 0.0, 1.0))


func _on_hurt(from: Hitbox) -> void:
	if health.is_dead():
		return
	# Wind-up armor (x, 18 Dec): mid-bite a hit still hurts but does not cancel the bite.
	if not AttackPlan.staggers(state_machine.get_current_name(), from):
		return
	state_machine.transition_to(&"Hit", {"hitbox": from})


func _on_died() -> void:
	state_machine.transition_to(&"Dead")
