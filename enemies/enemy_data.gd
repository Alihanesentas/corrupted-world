class_name EnemyData
extends Resource
## Everything that makes one enemy type (or a harder variant) different, as data.
## Stats use the same StatBlock as the player: a tougher Bug is the same .tres
## with more Integrity/Power/Clock points, no code change. Read-only at runtime.

@export var id: StringName
@export var display_name: String

## HP, damage and speed scaling. max_hp() comes from here.
@export var stats: StatBlock
## Main attack (bite, swarm strike). Damage is scaled by stats.power.
@export var attack: AttackData
@export var xp_reward: int = 10

@export_group("Heavy attack")
## The attack only a dodge escapes (x, 18 Dec 2026): longer orange "!!" tell, more damage and
## a lunge. Empty = this enemy only has its main attack. AttackPlan picks between the two.
@export var heavy_attack: AttackData
## Every Nth attack is the heavy one (3 = two light bites, then a heavy one).
@export var heavy_every: int = 3
## m/s forward push when the heavy attack's active frames open (fades by knockback friction).
@export var heavy_lunge_speed: float = 9.0

@export_group("Movement")
## Base speeds in m/s, scaled by stats.clock. Keep chase below the player's
## 6 m/s top speed so the player can escape (docs/level-metrics.md).
@export var patrol_speed: float = 2.0
@export var chase_speed: float = 4.5

@export_group("Perception")
## Sight cone: distance in metres and full opening angle in degrees.
@export var sight_range: float = 12.0
@export_range(10.0, 360.0) var sight_angle_deg: float = 90.0
## How far this enemy hears in metres. How it combines with the radius of
## Events.noise_emitted is decided in 5.1 Perception.
@export var hearing_radius: float = 8.0


func max_hp() -> int:
	return stats.max_hp() if stats else 100


func attack_damage() -> int:
	if attack == null:
		return 0
	return scale_damage(attack.damage)


## Any of this enemy's attacks' base damage, scaled by its Power.
func scale_damage(base: int) -> int:
	return stats.scale_damage(base) if stats else base


func patrol_speed_scaled() -> float:
	return patrol_speed * _speed_mult()


func chase_speed_scaled() -> float:
	return chase_speed * _speed_mult()


func _speed_mult() -> float:
	return stats.speed_multiplier() if stats else 1.0
