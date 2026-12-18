extends Node3D
## Skills test (7.3): the real player in the hub with two training dummies in a row to the
## north (Cache Dash goes through both), two Bugs east and west, and the HUD.
## debug_spend_integrity / _power / _clock (7, 8, 9) only mark Memory / Network / Storage
## repaired (no stat point is spent), which unlocks Cache Dash / Ping / Defrag Sweep.
## skill_1/2/3 (1, 2, 3) use them; debug_kill (F4) kills the player (skills refuse: busy).
## debug_add_xp (K) gives one level, so K twice opens Firewall (4) and K four times Kill -9 (5).
## The info line shows each skill's state and the last thing that happened.

@export var player: Player
@export var info: Label

const REGION_KEYS: Dictionary[StringName, StringName] = {
	&"debug_spend_integrity": &"memory",
	&"debug_spend_power": &"network",
	&"debug_spend_clock": &"storage",
}

var _skills: PlayerSkills
var _last: String = "-"


func _ready() -> void:
	Progression.reset()
	RegionState.reset()
	if not player.is_node_ready():
		await player.ready
	await get_tree().process_frame  # Progression adds PlayerSkills deferred
	_skills = player.get_node(^"PlayerSkills") as PlayerSkills
	_skills.skill_used.connect(func(s: SkillData) -> void: _note("used %s" % s.display_name))
	_skills.skill_refused.connect(func(s: SkillData, why: StringName) -> void:
		_note("%s refused: %s" % [s.display_name, why]))
	_skills.skill_ready.connect(func(s: SkillData) -> void: _note("%s ready" % s.display_name))
	Events.skill_unlocked.connect(func(id: StringName) -> void: _note("unlocked %s" % id))
	$RefreshTimer.timeout.connect(_refresh)
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	for action: StringName in REGION_KEYS:
		if event.is_action_pressed(action):
			Events.region_repaired.emit(REGION_KEYS[action])
			_note("repaired %s" % REGION_KEYS[action])
			return
	if event.is_action_pressed(&"debug_add_xp"):
		Progression.add_xp(Progression.xp_to_next() - Progression.xp)
		_note("level %d" % Progression.level)
		return
	if event.is_action_pressed(&"debug_kill"):
		player.health.kill()


func _note(text: String) -> void:
	_last = text
	_refresh()


func _refresh() -> void:
	if _skills == null:
		return
	var parts: PackedStringArray = []
	for i in _skills.skills.size():
		var s := _skills.skills[i]
		var state := "ready"
		if not Progression.is_skill_unlocked(s):
			state = "locked"
		elif _skills.cooldown_left(s) > 0.0:
			state = "%.1fs" % _skills.cooldown_left(s)
		parts.append("[%d] %s: %s" % [i + 1, s.display_name, state])
	info.text = "%s\nlast: %s\n[7] Memory  [8] Network  [9] Storage  [K] +1 level  [F4] die" % [
		"   ".join(parts), _last]
