extends Node
## Player progression (7.2): XP, level, stat points and the player's StatBlock.
## XP comes from Events.enemy_killed (the enemy's xp_reward), Events.region_repaired
## (region_xp, once per region) and add_xp() (hidden room rewards, pickups in 7.6).
## Each level needs 25 more XP than the one before (50, 75, 100 ...); XP above the
## threshold carries over, so one big reward can give several levels. Every level
## gives one stat point. Sends Events.xp_changed and Events.level_up; the HUD
## listens to those, nothing here knows the HUD.
## Stats: spend_point() spends a levelling point (Tab screen in 7.5), add_bonus() gives a
## free permanent point (hidden room rewards). Each player that enters the tree gets a
## PlayerStatLink child that applies the stats to it (HP, speed, hit damage).
## Progress lives for one run: dying keeps it, a new game (GameState loads
## GAME_SCENE) clears it, like RegionState.
## Skills (7.3): `skills` is the slot order (skill_1..5). Skills 1-3 unlock when their region
## is repaired (RegionState), skills 4-5 when the player reaches their level;
## Events.skill_unlocked follows skill_message_delay later. Each player also gets a
## PlayerSkills child that fires them.

## XP for repairing a region (each region pays once per run).
@export var region_xp: int = 100
## Real seconds between the repair and its XP, so the HUD shows "repaired" before "level up"
## (the HUD has one message line and would replace it at once).
@export var region_xp_delay: float = 1.5
## XP to go from level 1 to 2; every next level needs xp_step more.
@export var xp_base: int = 50
@export var xp_step: int = 25
## Highest level (x 19 Dec 2026, character growth 2a): XP past it is not counted.
@export var max_level: int = 10
## Starting stats of the player. Copied at start, the file on disk never changes.
@export var base_stats: StatBlock = preload("res://progression/player_stats.tres")
## Shared by the player's combo tracker and the Tab screen.
@export var combo_unlocks: ComboUnlocks = preload("res://progression/combo_unlocks.tres")
## Skills in slot order: skill_1 .. skill_5.
@export var skills: Array[SkillData] = [
	preload("res://progression/skills/cache_dash.tres"),
	preload("res://progression/skills/ping.tres"),
	preload("res://progression/skills/defrag_sweep.tres"),
	preload("res://progression/skills/firewall.tres"),
	preload("res://progression/skills/kill_nine.tres"),
]
## Real seconds between a repair and its "new skill" message, after the "repaired" and
## "level up" lines (the HUD has one message line).
@export var skill_message_delay: float = 3.0
## Given to each player: PlayerSkills with one SkillEffect child per skill.
@export var player_skills_scene: PackedScene = preload("res://progression/player_skills.tscn")
## The Tab screen (7.5), made once as a child of this autoload, so no level scene needs it.
@export var screen_scene: PackedScene = preload("res://progression/screen/progression_screen.tscn")

var level: int = 1
## XP collected inside the current level (0 .. xp_to_next() - 1).
var xp: int = 0
## Stat points earned by levelling and not spent yet.
var unspent_points: int = 0
## The player's live stats; the same object for the whole game (reset zeroes it), so links
## stay connected to its changed signal.
var stats: StatBlock

var _paid_regions: Array[StringName] = []
## Bumped by reset(), so XP still waiting from the last run is dropped.
var _run: int = 0


func _ready() -> void:
	stats = base_stats.duplicate()
	get_tree().node_added.connect(_on_node_added)
	# At game start the autoloads and the main scene enter the tree in one pass and only
	# then get _ready, so node_added has already gone by for a player in the main scene (F6).
	for node in get_tree().get_nodes_in_group(&"player"):
		_on_node_added(node)
	Events.enemy_killed.connect(_on_enemy_killed)
	Events.region_repaired.connect(_on_region_repaired)
	RegionState.region_flag_set.connect(_on_region_flag_set)
	GameState.scene_change_started.connect(_on_scene_change_started)
	# After `stats` exists: the screen listens to stats.changed in its _ready.
	add_child(screen_scene.instantiate())


## XP needed to leave `at_level` (default: the current level).
func xp_to_next(at_level: int = -1) -> int:
	if at_level < 1:
		at_level = level
	return xp_base + (at_level - 1) * xp_step


## Adds XP, levels up as many times as it covers, then tells the HUD.
func add_xp(amount: int) -> void:
	if amount <= 0:
		return
	if level >= max_level:
		return
	xp += amount
	while level < max_level and xp >= xp_to_next():
		xp -= xp_to_next()
		level += 1
		unspent_points += 1
		Events.level_up.emit(level)
		_announce_level_skills(level)
	if level >= max_level:
		xp = 0
	Events.xp_changed.emit(xp, xp_to_next(), level)


## Spends one levelling point on `stat`. False when there is no point left.
func spend_point(stat: StatBlock.Stat) -> bool:
	if unspent_points <= 0:
		return false
	unspent_points -= 1
	stats.add_point(stat)
	return true


## True when the skill's region is repaired (no level condition is used, 7.3).
func is_skill_unlocked(skill: SkillData) -> bool:
	return skill.is_unlocked(RegionState.repaired_regions(), level)


## A permanent point that costs nothing (hidden room rewards).
func add_bonus(stat: StatBlock.Stat) -> void:
	stats.add_point(stat)


## Back to level 1 with nothing (new game; tests).
func reset() -> void:
	level = 1
	xp = 0
	unspent_points = 0
	stats.integrity = base_stats.integrity
	stats.power = base_stats.power
	stats.clock = base_stats.clock
	stats.emit_changed()
	_paid_regions.clear()
	PerkBook.clear()
	_run += 1
	Events.xp_changed.emit(xp, xp_to_next(), level)


## Attach the combo guard independently of the player's deferred stat and skill setup.
func _on_node_added(node: Node) -> void:
	if node is PlayerCombat and node.body is Player:
		_attach_combo_guard(node)
	if node is Player:
		# An F6 scene can already be in the tree when this autoload connects.
		var combat := node.get_node_or_null(^"PlayerCombat") as PlayerCombat
		if combat != null:
			_attach_combo_guard(combat)
	if node is Player and not node.has_meta(&"stat_link"):
		node.set_meta(&"stat_link", true)
		var link := PlayerStatLink.new()
		link.name = &"PlayerStatLink"
		link.player = node
		link.stats = stats
		node.add_child.call_deferred(link)  # the player is still entering the tree
		var player_skills := player_skills_scene.instantiate() as PlayerSkills
		player_skills.player = node
		player_skills.skills = skills
		node.add_child.call_deferred(player_skills)
		# Perks and the level glow (x, 19 Dec 2026), beside the stat link.
		var perks := PerkLink.new()
		perks.name = &"PerkLink"
		perks.player = node
		perks.stat_link = link
		node.add_child.call_deferred(perks)
		var glow := LevelGlow.new()
		glow.name = &"LevelGlow"
		node.add_child.call_deferred(glow)


func _attach_combo_guard(combat: PlayerCombat) -> void:
	if combat.tracker is LevelComboTracker:
		return
	var tracker := LevelComboTracker.new()
	tracker.step = combat.tracker.step
	tracker.last_weapon = combat.tracker.last_weapon
	combat.tracker = tracker
	var guard := ComboInputGuard.new()
	guard.name = &"ComboInputGuard"
	guard.combat = combat
	combat.add_child.call_deferred(guard)


func _on_enemy_killed(_enemy_id: StringName, enemy_xp: int, _position: Vector3) -> void:
	add_xp(enemy_xp)


func _on_region_repaired(region_id: StringName) -> void:
	if _paid_regions.has(region_id):
		return
	_paid_regions.append(region_id)
	if region_xp_delay <= 0.0:
		add_xp(region_xp)
		return
	var run := _run
	await get_tree().create_timer(region_xp_delay, false, false, true).timeout
	if run == _run:
		add_xp(region_xp)


## Announces the skills this region unlocks, after skill_message_delay.
## Skills with no region that open at `new_level` (Firewall at 3, Kill -9 at 5): their
## skill_unlocked comes skill_message_delay after the "level up" line, like a region's.
func _announce_level_skills(new_level: int) -> void:
	var opened: Array[StringName] = []
	for skill in skills:
		if skill.unlock_region == &"" and skill.required_level == new_level:
			opened.append(skill.id)
	if opened.is_empty():
		return
	var run := _run
	if skill_message_delay > 0.0:
		await get_tree().create_timer(skill_message_delay, false, false, true).timeout
	if run != _run:
		return
	for id in opened:
		Events.skill_unlocked.emit(id)


func _on_region_flag_set(region_id: StringName) -> void:
	var run := _run
	if skill_message_delay > 0.0:
		await get_tree().create_timer(skill_message_delay, false, false, true).timeout
	if run != _run:
		return
	for skill in skills:
		if skill.unlock_region == region_id:
			Events.skill_unlocked.emit(skill.id)


func _on_scene_change_started(path: String) -> void:
	if path == GameState.GAME_SCENE:
		reset()
