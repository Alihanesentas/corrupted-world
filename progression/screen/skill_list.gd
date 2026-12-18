class_name SkillList
extends VBoxContainer
## Skill lines of the Tab screen (7.5): key, name, total cooldown, and for a locked skill
## the region that unlocks it. One Label per skill, made once and only rewritten after.

@export var font_size: int = 16
@export var unlocked_colour: Color = Color(0.72, 0.92, 0.74)
@export var locked_colour: Color = Color(0.35, 0.4, 0.35)


## Rewrites the lines for `skills` in slot order (skill_1, skill_2 ...).
func show_skills(skills: Array[SkillData]) -> void:
	_match_count(skills.size())
	for i in skills.size():
		var skill := skills[i]
		var label := get_child(i) as Label
		var unlocked: bool = Progression.is_skill_unlocked(skill)
		label.text = line_text(skill, i, unlocked)
		label.add_theme_color_override(&"font_color", unlocked_colour if unlocked else locked_colour)


## "[1] Cache Dash      cooldown 4s" or "... LOCKED: repair MEMORY".
static func line_text(skill: SkillData, slot: int, unlocked: bool) -> String:
	var key := ControlsList.action_keys(StringName("skill_%d" % (slot + 1)))
	var state := "ready" if unlocked else _lock_text(skill)
	return "[%s] %-14s cooldown %ss   %s" % [key, skill.display_name, _seconds(skill.cooldown), state]


## What opens a locked skill: its region, or its level for a skill with no region.
static func _lock_text(skill: SkillData) -> String:
	if skill.unlock_region != &"":
		return "LOCKED: repair %s" % String(skill.unlock_region).to_upper()
	return "LOCKED: level %d" % skill.required_level


static func _seconds(value: float) -> String:
	return str(int(value)) if is_equal_approx(value, roundf(value)) else "%.1f" % value


func _match_count(count: int) -> void:
	while get_child_count() < count:
		var label := Label.new()
		label.add_theme_font_size_override(&"font_size", font_size)
		label.add_theme_color_override(&"font_outline_color", Color.BLACK)
		label.add_theme_constant_override(&"outline_size", 3)
		add_child(label)
	while get_child_count() > count:
		var extra := get_child(get_child_count() - 1)
		remove_child(extra)
		extra.queue_free()
