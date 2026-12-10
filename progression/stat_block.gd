class_name StatBlock
extends Resource
## Stat points (Integrity, Power, Clock) and the formulas that turn them into
## real values. Only points change at runtime; the formulas live here only.
## The player duplicates its StatBlock before spending points, so the .tres on
## disk is never changed. Enemies get harder by having more points (EnemyData).

enum Stat { INTEGRITY, POWER, CLOCK }

@export_group("Points")
@export var integrity: int = 0
@export var power: int = 0
@export var clock: int = 0

@export_group("Formula")
## Max HP with zero Integrity points.
@export var base_hp: int = 100
@export var hp_per_integrity: int = 10
## Each Power point adds this fraction to damage (0.08 = +8%).
@export var damage_per_power: float = 0.08
## Each Clock point adds this fraction to move and attack speed.
@export var speed_per_clock: float = 0.05


func max_hp() -> int:
	return base_hp + integrity * hp_per_integrity


func damage_multiplier() -> float:
	return 1.0 + power * damage_per_power


func speed_multiplier() -> float:
	return 1.0 + clock * speed_per_clock


## Base damage (from AttackData) scaled by Power, never below 1.
func scale_damage(base_damage: int) -> int:
	return maxi(roundi(base_damage * damage_multiplier()), 1)


func get_points(stat: Stat) -> int:
	match stat:
		Stat.INTEGRITY:
			return integrity
		Stat.POWER:
			return power
		_:
			return clock


## Spends one point on a stat. Listeners use the Resource's changed signal.
func add_point(stat: Stat) -> void:
	match stat:
		Stat.INTEGRITY:
			integrity += 1
		Stat.POWER:
			power += 1
		Stat.CLOCK:
			clock += 1
	emit_changed()
