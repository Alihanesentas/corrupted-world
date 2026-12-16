class_name MusicHeat
extends Resource
## How hot the fight is for the music (10.2; crescendo and enemy count, x 17 Dec 2026).
## Two numbers: `goal` jumps up on hits and kills, holds, then falls; `value` (what the
## mix hears) follows the goal slowly upward and faster downward, so the music swells
## into a fight over a few seconds instead of switching. The number of enemies fighting
## the player sets a floor under the goal, so a big swarm keeps it at full crescendo
## between hits. While value lags behind the goal, swell() drives the riser layer.

## Goal added by a hit and by a killing hit (heat is 0-1).
@export var per_hit: float = 0.12
@export var per_kill: float = 0.3
## A takedown sets the goal to at least this.
@export var takedown: float = 0.8
## Real seconds after the last hit before the goal starts to fall, and its fall per second.
@export var hold: float = 4.0
@export var decay: float = 0.12
## How fast the heard heat climbs toward the goal (per second: 0.3 = full in ~3 s) and
## how fast it drops back.
@export var rise_speed: float = 0.3
@export var fall_speed: float = 0.6
## Goal floor by the number of enemies fighting the player: index = count (the last
## entry counts for more). 1 -> 0.25, 3 -> 0.55, 6+ -> 0.95.
@export var floor_by_count: PackedFloat32Array = PackedFloat32Array([0.0, 0.25, 0.4, 0.55, 0.7, 0.85, 0.95])
## Riser loudness per unit of (goal - heard heat).
@export var swell_gain: float = 3.0

var goal: float = 0.0
var value: float = 0.0
## Enemies fighting the player now (from EngagedEnemies).
var engaged: int = 0
var _since_hit: float = INF


## A hit or event: raise the goal by `amount`, to at least `at_least`, and restart the hold.
func add(amount: float, at_least: float = 0.0) -> void:
	goal = clampf(maxf(goal + amount, at_least), 0.0, 1.0)
	_since_hit = 0.0


func count_floor() -> float:
	if floor_by_count.is_empty():
		return 0.0
	return floor_by_count[mini(engaged, floor_by_count.size() - 1)]


## One real-time step. `boss` holds the goal at 1; paused freezes everything.
func step(delta: float, paused: bool, boss: bool) -> void:
	if paused:
		return
	_since_hit += delta
	if _since_hit > hold:
		goal = maxf(goal - decay * delta, 0.0)
	goal = maxf(goal, count_floor())
	if boss:
		goal = 1.0
	value = move_toward(value, goal, (rise_speed if goal > value else fall_speed) * delta)


## 0-1: how hard the riser should build now (only while climbing).
func swell() -> float:
	return clampf((goal - value) * swell_gain, 0.0, 1.0)


func reset() -> void:
	goal = 0.0
	value = 0.0
	engaged = 0
	_since_hit = INF
