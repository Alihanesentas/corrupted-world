class_name StatRow
extends HBoxContainer
## One stat line of the Tab screen (7.5): cursor, name, points, [-] / [+] and what the points do.
## The row only shows and reports clicks; the screen decides what a click does.

signal add_requested(row: StatRow)
signal remove_requested(row: StatRow)
## The mouse moved onto the row.
signal hovered(row: StatRow)

@export var stat: StatBlock.Stat = StatBlock.Stat.INTEGRITY
@export var stat_name: String = "INTEGRITY"

@onready var _cursor: Label = %Cursor
@onready var _name: Label = %StatName
@onready var _points: Label = %Points
@onready var _minus: Button = %Minus
@onready var _plus: Button = %Plus
@onready var _effect: Label = %Effect


func _ready() -> void:
	_name.text = stat_name
	_plus.pressed.connect(func() -> void: add_requested.emit(self))
	_minus.pressed.connect(func() -> void: remove_requested.emit(self))
	mouse_entered.connect(func() -> void: hovered.emit(self))


## Shows the stat's points and, with `pending` points not applied yet, what it would become.
## [+] is off when no free point is left, [-] when nothing is placed on this stat.
func show_values(stats: StatBlock, pending: int, selected: bool, can_add: bool) -> void:
	var preview := stats
	if pending > 0:
		preview = stats.duplicate()
		for i in pending:
			preview.add_point(stat)
	_points.text = str(stats.get_points(stat)) + (" (+%d)" % pending if pending > 0 else "")
	_effect.text = effect_text(preview)
	_cursor.text = ">" if selected else " "
	_plus.disabled = not can_add
	_minus.disabled = pending <= 0


## What the points do, from StatBlock's formulas (the numbers live there only).
func effect_text(stats: StatBlock) -> String:
	match stat:
		StatBlock.Stat.INTEGRITY:
			return "max HP %d" % stats.max_hp()
		StatBlock.Stat.POWER:
			return "damage x%.2f" % stats.damage_multiplier()
		_:
			return "speed x%.2f" % stats.speed_multiplier()
