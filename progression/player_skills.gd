class_name PlayerSkills
extends Node3D
## The player's skills (7.3): skill_1..5 use Progression.skills[0..4] when the skill is
## unlocked (its region repaired, or for 4 and 5 the player's level), its cooldown is over
## and the player is free to act.
## This node only decides "may it fire" and counts cooldowns; what a skill does is the
## SkillEffect child whose `skill` matches (Cache Dash, Ping, Defrag Sweep), run on use.
## Progression adds player_skills.tscn as a child of each player, like PlayerStatLink:
## player/ unchanged. Node3D, so the effects' hitboxes move with the player.

## A skill fired; its effect runs now.
signal skill_used(skill: SkillData)
## A press did nothing. reason: &"locked", &"cooldown", &"busy" or &"no_target".
signal skill_refused(skill: SkillData, reason: StringName)
## A cooldown ended (the skill can be used again).
signal skill_ready(skill: SkillData)

## Input actions, slot i uses skills[i].
const ACTIONS: Array[StringName] = [&"skill_1", &"skill_2", &"skill_3", &"skill_4", &"skill_5"]
## Player states that block a skill (mid-swing, takedown, dead).
const BUSY_STATES: Array[StringName] = [&"Attack", &"Takedown", &"Dead"]

var player: Player
## Skill per slot, from Progression.
var skills: Array[SkillData] = []

## Seconds left per skill id (game time, so pause and slow motion stretch it).
var _cooldowns: Dictionary[StringName, float] = {}
## Effect node per skill id.
var _effects: Dictionary[StringName, SkillEffect] = {}


func _ready() -> void:
	set_process(false)
	for child in get_children():
		var effect := child as SkillEffect
		if effect and effect.skill:
			effect.player = player
			_effects[effect.skill.id] = effect


func _unhandled_input(event: InputEvent) -> void:
	for i in ACTIONS.size():
		if event.is_action_pressed(ACTIONS[i]):
			if i < skills.size():
				try_use(skills[i])
			get_viewport().set_input_as_handled()
			return


func _process(delta: float) -> void:
	for id: StringName in _cooldowns.keys():
		_cooldowns[id] -= delta
		if _cooldowns[id] <= 0.0:
			_cooldowns.erase(id)
			var skill := _skill_by_id(id)
			if skill:
				skill_ready.emit(skill)
			Events.skill_ready.emit(id)
	if _cooldowns.is_empty():
		set_process(false)


## Fires `skill` if it may; true when it fired.
func try_use(skill: SkillData) -> bool:
	var reason := refusal(skill)
	if reason != &"":
		skill_refused.emit(skill, reason)
		return false
	if skill.cooldown > 0.0:
		_cooldowns[skill.id] = skill.cooldown * PerkBook.cooldown_scale()
		set_process(true)
		Events.skill_cooldown_started.emit(skill.id, _cooldowns[skill.id])
	skill_used.emit(skill)
	var effect: SkillEffect = _effects.get(skill.id)
	if effect:
		effect.run()
	return true


## Why `skill` cannot fire now, or &"" when it can.
func refusal(skill: SkillData) -> StringName:
	if not Progression.is_skill_unlocked(skill):
		return &"locked"
	if cooldown_left(skill) > 0.0:
		return &"cooldown"
	if player.health.is_dead() or BUSY_STATES.has(player.state_machine.get_current_name()):
		return &"busy"
	var effect: SkillEffect = _effects.get(skill.id)
	if effect and not effect.can_run():
		return &"no_target"
	return &""


func cooldown_left(skill: SkillData) -> float:
	return _cooldowns.get(skill.id, 0.0)


func _skill_by_id(id: StringName) -> SkillData:
	for skill in skills:
		if skill.id == id:
			return skill
	return null
