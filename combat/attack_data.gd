class_name AttackData
extends Resource
## One attack as data: damage, timing and the combo step that may follow it.
## Shared by the player (cable combo) and enemies (Bug bite). All times are in
## seconds from the moment the attack starts.

## How the data cable moves in this hit (CableDriver). NONE = not a cable hit:
## the hit area is the box in front of the body instead of the cable tip.
enum CableMove { NONE, LASH_TO_RIGHT, LASH_TO_LEFT, STAB, SWEEP }

@export var id: StringName
## Generic body animation to play (strike, cast). Cable motion is our own code.
@export var animation: StringName
## Seconds of the clip that are used; the rest (a long recovery) is cut.
## 0 = the whole clip. The used part is fitted to `duration`.
@export var clip_end: float = 0.0
@export var cable_move: CableMove = CableMove.NONE

@export_group("Damage")
## Base damage before the attacker's StatBlock power multiplier.
@export var damage: int = 10
## Push strength given to the target's Hitbox (see Hitbox.knockback).
@export var knockback: float = 4.0
## How far the attack reaches in metres. AI uses it to decide when to swing.
@export var reach: float = 2.0
## Side-to-side size of the box hit area in metres (not used by cable hits).
@export var width: float = 1.5
## Total angle around the attacker's facing the hit may land in, in degrees: 180 = the
## front half, 360 = all round (spins). A cable that swings wide past it still does not
## hit what stands beside or behind (x, 17 Dec 2026).
@export_range(20.0, 360.0) var hit_arc: float = 180.0

@export_group("Timing")
## Total length of the attack; the attacker is busy until this ends.
@export var duration: float = 0.5
## Hitbox is switched on between these two times (the "active frames").
@export var active_start: float = 0.15
@export var active_end: float = 0.3
## Hits inside the active window. Above 1 the window is cut into that many
## pulses with a short gap after each, so a spin can hit the same target again.
@export_range(1, 8) var hits: int = 1

@export_group("Effects")
## Spawned at the attacker's feet each time the hitbox switches on (finishers).
@export var effect: PackedScene
@export var effect_color: Color = Color(1.0, 0.85, 0.45)

@export_group("Feel")
## Real seconds the game nearly freezes when this attack connects (hitstop, 4.7).
@export_range(0.0, 0.3) var hit_stop: float = 0.05
## Camera shake added on contact, 0-1 (trauma, 4.7).
@export_range(0.0, 1.0) var shake: float = 0.2

@export_group("Combo")
## Attack that follows if attack is pressed again in time. Null = combo ends.
@export var next_attack: AttackData
## Seconds after duration during which the next press still chains the combo.
@export var combo_window: float = 0.25


## True while the hitbox should be on, t = seconds since the attack started.
func is_active_at(t: float) -> bool:
	if t < active_start or t >= active_end:
		return false
	if hits <= 1:
		return true
	var pulse := (active_end - active_start) / hits
	return fmod(t - active_start, pulse) < pulse * 0.6  # on 60 %, off 40 %


## True if a press at time t continues into next_attack.
func can_chain_at(t: float) -> bool:
	return next_attack != null and t >= active_start and t <= duration + combo_window
