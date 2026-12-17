class_name CombatMember
extends Node
## One enemy's link to the CombatDirector of the target it fights (x, 17 Dec 2026). Follows
## the enemy's StateMachine: in a fighting state it is a member of the director (a place on
## the ring, a chance for a turn); in any other state it leaves. A turn is kept only from a
## fighting state into the attack state and is given back as soon as the attack ends.
## The enemy's states only ask: slot(), try_attack(), has_turn().

## States in which the enemy fights the target (stays on the ring).
@export var fight_states: Array[StringName] = [&"Chase", &"Attack", &"Hit"]
## The state that uses a turn. Leaving it gives the turn back.
@export var attack_state: StringName = &"Attack"
## A turn not used within this many seconds is given back (the way in was blocked).
@export var turn_time: float = 2.0

## The enemy; it must have target() -> Node3D.
var enemy: Node3D
var director: CombatDirector
var _machine: StateMachine
var _turn_left: float = 0.0


## Connects to the enemy's state machine. Called by the enemy in its _ready.
func setup(owner_enemy: Node3D, machine: StateMachine) -> void:
	enemy = owner_enemy
	_machine = machine
	machine.state_changed.connect(_on_state_changed)


func _physics_process(delta: float) -> void:
	if director == null or not director.has_turn(enemy):
		return
	_turn_left -= delta
	if _turn_left <= 0.0 and _machine.get_current_name() != attack_state:
		director.release_attack(enemy)


## Where the enemy should wait: its place on the director's ring.
func slot() -> Vector3:
	_join()
	return director.slot_for(enemy) if director != null else enemy.global_position


## True if a turn is free (takes nothing).
func can_attack() -> bool:
	_join()
	return director != null and director.can_attack(enemy)


## Takes a turn if one is free; it must be used within turn_time.
func try_attack() -> bool:
	_join()
	if director == null or not director.try_take_attack(enemy):
		return false
	_turn_left = turn_time
	return true


func has_turn() -> bool:
	return director != null and director.has_turn(enemy)


## Gives the turn back without leaving the ring (e.g. the way in took too long).
func release() -> void:
	if director != null:
		director.release_attack(enemy)


func is_feinting() -> bool:
	return director != null and director.is_feinting(enemy)


## Ring distance plus a metre: closer than this the enemy may ask for a turn.
func engage_distance() -> float:
	return director.ring_radius + 1.0 if director != null else 5.0


func leave() -> void:
	if director != null and is_instance_valid(director):
		director.leave(enemy)
	director = null


func _join() -> void:
	if director != null and is_instance_valid(director):
		director.join(enemy)
		return
	var t: Node3D = enemy.call(&"target")
	director = CombatDirector.of(t)
	if director != null:
		director.join(enemy)


func _on_state_changed(from: StringName, to: StringName) -> void:
	if not fight_states.has(to):
		leave()
	elif from == attack_state or to != attack_state:
		release()


func _exit_tree() -> void:
	leave()
