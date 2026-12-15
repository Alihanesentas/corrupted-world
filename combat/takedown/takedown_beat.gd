class_name TakedownBeat
extends Resource
## One move of a takedown (4.14): a clip fitted to `duration`, and the blow it lands.

## Clip name as the AnimationTree knows it ("ual2/Sword_Regular_A", "Punch_Cross"...).
@export var animation: StringName
## Seconds this move takes (game time).
@export var duration: float = 0.4
## Seconds of the clip to show (0 = all of it); the rest is cut, like AttackData.clip_end.
@export var clip_end: float = 0.0

@export_group("Blow")
## Seconds into the move when the blow lands (-1 = a move without a blow).
@export var impact_at: float = 0.2
## Size of the blood burst (1 = a normal hit).
@export var impact_strength: float = 2.0
## This blow ends the enemy: it shatters and dies. Only the last blow should.
@export var kills: bool = false
## Short freeze on the blow, in real seconds.
@export var hit_stop: float = 0.06
## Camera shake (trauma, 0-1) added on the blow.
@export_range(0.0, 1.0) var shake: float = 0.35
