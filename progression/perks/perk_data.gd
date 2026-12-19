class_name PerkData
extends Resource
## One perk (x 19 Dec 2026, character growth decision 1a): every 2 levels the player picks one
## of three, the next untaken perk of each stat branch. What a perk does lives in PerkBook's
## getters and PerkLink, keyed by id; this is its name, branch, order and line of text.

@export var id: StringName = &""
@export var display_name: String = ""
## The stat branch it belongs to; offers show one per branch.
@export var branch: StatBlock.Stat = StatBlock.Stat.INTEGRITY
## Order inside its branch: tier 1 is offered before tier 2.
@export var tier: int = 1
## One line for the Tab screen.
@export var text: String = ""
