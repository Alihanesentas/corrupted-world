class_name VirusTactics
extends Node
## The Virus boss's choice of what to do next (9.3). Chase asks next_action() every frame
## while it walks to the player; an empty answer means keep walking. Rules, first match wins:
##   1. Summon Bugs, when its cooldown for this phase is over and few minions are alive.
##   2. Glitch zones (phase 2+), when its cooldown is over.
##   3. A counter move against the learned weapon (VirusHabits), with this phase's chance:
##      close-range weapons (blade, hammer) get Repulse, long ones (cable, hook) get Lunge.
##      Each move opens only in its phase (B5a, x 18 Dec 2026): phase 1 teaches the swing
##      and the summon, phase 2 adds Lunge and Glitch, phase 3 adds Repulse.
##   4. Melee, when the player is in reach and the swing cooldown is over.
## Each list below has one value per phase (phase 1 first); 0 cooldown = never in that phase.

@export var habits: VirusHabits

@export_group("Summon")
@export var summon_cooldown: PackedFloat32Array = PackedFloat32Array([12.0, 20.0, 0.0])
## No summon while this many minions are still alive.
@export var max_minions: int = 3

@export_group("Glitch")
@export var glitch_cooldown: PackedFloat32Array = PackedFloat32Array([0.0, 9.0, 7.0])

@export_group("Counter")
## Seconds between two counter moves.
@export var counter_cooldown: PackedFloat32Array = PackedFloat32Array([6.0, 5.0, 2.5])
## Chance (0-1) to counter when a counter is ready and fits the distance (x 2a: phase 3
## counters much more often).
@export var counter_chance: PackedFloat32Array = PackedFloat32Array([0.35, 0.5, 0.85])
## Counter move for each learned weapon.
@export var counter_moves: Dictionary[StringName, StringName] = {
	&"kill_blade": &"Repulse", &"format_hammer": &"Repulse",
	&"data_cable": &"Lunge", &"fetch_hook": &"Lunge",
}
## First phase in which each counter move may be used (missing: every phase).
@export var move_from_phase: Dictionary[StringName, int] = {&"Lunge": 2, &"Repulse": 3}
## Repulse only when the player is this close (the pulse's reach).
@export var repulse_range: float = 5.0
## Lunge only between these distances (closer: a swing is enough).
@export var lunge_min: float = 4.0
@export var lunge_max: float = 12.0
## Seed for the counter dice; 0 = random every run (tests set one).
@export var rng_seed: int = 0

## Game seconds left per action before it can be picked again.
var cooldowns: Dictionary[StringName, float] = {}
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	if rng_seed != 0:
		_rng.seed = rng_seed
	reset()


func _physics_process(delta: float) -> void:
	for action in cooldowns:
		cooldowns[action] = maxf(cooldowns[action] - delta, 0.0)


## What to do now, or empty to keep walking. melee_ready: in reach and the swing is ready.
func next_action(phase: int, distance: float, minions: int, melee_ready: bool) -> StringName:
	if _ready_in_phase(&"Summon", summon_cooldown, phase) and minions < max_minions:
		return &"Summon"
	if _ready_in_phase(&"Glitch", glitch_cooldown, phase):
		return &"Glitch"
	var counter := counter_for(distance, phase)
	if not counter.is_empty() and _ready_in_phase(&"Counter", counter_cooldown, phase):
		# A miss on the dice still uses the cooldown, so the chance is per window, not per frame.
		used(&"Counter", phase)
		if _rng.randf() < _per_phase(counter_chance, phase):
			return counter
	if melee_ready:
		return &"Melee"
	return &""


## The counter move against the learned weapon if it fits the distance and is open in this
## phase, else empty.
func counter_for(distance: float, phase: int = 3) -> StringName:
	if habits == null or habits.learned_weapon.is_empty():
		return &""
	var move: StringName = counter_moves.get(habits.learned_weapon, &"")
	if phase < move_from_phase.get(move, 1):
		return &""
	if move == &"Repulse" and distance > repulse_range:
		return &""
	if move == &"Lunge" and (distance < lunge_min or distance > lunge_max):
		return &""
	return move


## Starts the cooldown of an action (states call it when they start).
func used(action: StringName, phase: int) -> void:
	var list := _list_for(action)
	cooldowns[action] = _per_phase(list, phase) if list.size() > 0 else 0.0


## Fight start: the first summon waits one full cooldown; glitch and counter are free.
func reset() -> void:
	cooldowns = {&"Summon": _per_phase(summon_cooldown, 1), &"Glitch": 0.0, &"Counter": 0.0}


func _ready_in_phase(action: StringName, list: PackedFloat32Array, phase: int) -> bool:
	return _per_phase(list, phase) > 0.0 and cooldowns.get(action, 0.0) <= 0.0


func _list_for(action: StringName) -> PackedFloat32Array:
	match action:
		&"Summon": return summon_cooldown
		&"Glitch": return glitch_cooldown
		&"Counter": return counter_cooldown
	return PackedFloat32Array()


static func _per_phase(list: PackedFloat32Array, phase: int) -> float:
	if list.is_empty():
		return 0.0
	return list[clampi(phase - 1, 0, list.size() - 1)]
