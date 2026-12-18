class_name VirusMoves
extends Resource
## Timing and strength of the Virus boss's special moves (9.3). Every move has a wind-up
## (the telegraph: the model swells, the player's cue to react) and a recovery (the
## player's window to hit back). The melee swing itself lives in virus_data.tres.

@export_group("Summon")
@export var summon_windup: float = 1.0
@export var summon_recover: float = 0.6

@export_group("Glitch")
@export var glitch_windup: float = 0.7
@export var glitch_recover: float = 0.5

@export_group("Repulse")
## Pulse around the boss against close-range weapons (blade, hammer).
@export var repulse_windup: float = 0.8
@export var repulse_recover: float = 0.6
@export var repulse_damage: int = 16
@export var repulse_knockback: float = 14.0

@export_group("Lunge")
## Dash at the player against long-range weapons (cable, hook).
## 0.8 s (x 18 Dec 2026, B3a): long enough to read the floor line and dodge.
@export var lunge_windup: float = 0.8
@export var lunge_distance: float = 9.0
@export var lunge_time: float = 0.35
@export var lunge_recover: float = 0.7
@export var lunge_damage: int = 22
@export var lunge_knockback: float = 9.0

@export_group("Phase shift")
## Seconds the boss is untouchable while it changes phase; ends with a push.
@export var shift_time: float = 1.6
@export var shift_damage: int = 8
@export var shift_knockback: float = 16.0

@export_group("Stagger")
## Damage the player has to deal for one stagger (B4a, x 18 Dec 2026).
@export var poise: int = 60
## Seconds the boss reels and does nothing.
@export var stagger_time: float = 0.8
## The body flashes this colour on every hit that does damage.
@export var hit_flash_color: Color = Color(1.0, 1.0, 1.0, 0.9)
@export var hit_flash_time: float = 0.12

@export_group("Last phase")
## From this phase on every attack wind-up is shorter (B5a, x 18 Dec 2026)...
@export var fast_phase: int = 3
## ...by this factor...
@export var fast_windup_scale: float = 0.85
## ...but never below this many seconds, so it can still be read and dodged.
@export var min_windup: float = 0.5

@export_group("Turns")
## Seconds between the end of one attack and the start of the next, boss and minions
## together (B6, x 18 Dec 2026: one queue on the player's CombatDirector).
@export var turn_gap: float = 0.5

@export_group("Telegraph")
## How much the model swells during a wind-up.
@export var telegraph_scale: float = 1.12
@export var pulse_time: float = 0.15
