class_name BloodPaletteSet
extends Resource
## The blood palettes of the game (2.5): one per enemy id, and a default for the player,
## the training dummy and any enemy without its own entry. Edited in palettes.tres.

@export var default_palette: BloodPalette
## Enemy id (EnemyData.id, e.g. &"bug") → its palette.
@export var by_enemy: Dictionary = {}


func pick(enemy_id: StringName) -> BloodPalette:
	if by_enemy.has(enemy_id):
		return by_enemy[enemy_id] as BloodPalette
	return default_palette if default_palette else BloodPalette.new()
