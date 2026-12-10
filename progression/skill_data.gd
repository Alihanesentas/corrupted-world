class_name SkillData
extends Resource
## One unlockable skill (Cache Dash, Ping, Defrag Sweep) as data: name, text,
## cooldown and unlock condition. What the skill does is code in stage 7.3.

@export var id: StringName
@export var display_name: String
@export_multiline var description: String
@export var cooldown: float = 5.0
## Optional hit the skill deals (Defrag Sweep). Null for non-damaging skills.
@export var attack: AttackData

@export_group("Unlock")
## Region whose repair unlocks it: &"memory", &"network" or &"storage".
## Empty = no region needed.
@export var unlock_region: StringName
## Minimum player level, 0 = no level needed.
@export var required_level: int = 0


## Both conditions must hold. The caller passes repaired regions (GameState flags).
func is_unlocked(repaired_regions: Array[StringName], player_level: int) -> bool:
	var region_ok: bool = unlock_region == &"" or repaired_regions.has(unlock_region)
	return region_ok and player_level >= required_level
