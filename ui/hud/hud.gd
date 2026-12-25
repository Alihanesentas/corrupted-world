class_name Hud
extends CanvasLayer
## In-game HUD (8.2) in the terminal look. Never polls: every part changes only
## when an Events signal arrives. HP bar (flashes on a hit), XP bar (hidden
## until progression sends xp_changed), short messages (checkpoint, level up,
## repaired region, new skill) and the death screen until the respawn. The skill strip at
## the bottom is its own scene (SkillBar), signal-driven the same way.

## Seconds a message stays before it fades.
@export var toast_seconds: float = 2.0
@export var death_fade_seconds: float = 0.6

@onready var _health: AsciiBar = %Health
@onready var _xp: AsciiBar = %Xp
@onready var _toast: Label = %Toast
@onready var _death: Control = %DeathScreen
@onready var _death_sub: Label = $Root/DeathScreen/Sub
@onready var _respawn_text: String = _death_sub.text

var _toast_tween: Tween
var _death_tween: Tween


func _ready() -> void:
	_xp.visible = false
	var hint := StatsHint.new()
	hint.name = "StatsHint"
	_xp.get_parent().add_child(hint)
	var lives := LivesLabel.new()
	lives.name = "Lives"
	_health.add_sibling(lives)
	_toast.visible = false
	_death.visible = false
	Events.player_health_changed.connect(_health.set_value)
	Events.player_damaged.connect(_on_player_damaged)
	Events.player_died.connect(_on_player_died)
	Events.player_respawned.connect(_on_player_respawned)
	Events.checkpoint_reached.connect(_on_checkpoint_reached)
	Events.xp_changed.connect(_on_xp_changed)
	Events.level_up.connect(_on_level_up)
	Events.region_repaired.connect(_on_region_repaired)
	Events.skill_unlocked.connect(_on_skill_unlocked)
	Events.takedown_started.connect(_on_takedown_started)
	Events.system_event_started.connect(_on_system_event_started)
	Events.system_event_finished.connect(_on_system_event_finished)
	Events.shard_collected.connect(_on_shard_collected)
	Events.clue_found.connect(_on_clue_found)
	Events.save_committed.connect(func(text: String) -> void: show_message("> " + text))
	Events.repair_pr_opened.connect(func(_r: StringName, text: String) -> void:
		show_message("> " + text))


## Shows one line in the middle of the screen, then fades it.
func show_message(text: String) -> void:
	_toast.text = text
	_toast.visible = true
	_toast.modulate.a = 1.0
	if _toast_tween:
		_toast_tween.kill()
	_toast_tween = create_tween().set_ignore_time_scale()
	_toast_tween.tween_interval(toast_seconds)
	_toast_tween.tween_property(_toast, ^"modulate:a", 0.0, 0.4)
	_toast_tween.tween_callback(_toast.hide)


func _on_player_damaged(_current_hp: int, _max_hp: int) -> void:
	_health.flash()


func _on_player_died() -> void:
	# GameState heard player_died first (autoload), so lives is already counted down.
	_death_sub.text = _respawn_text if GameState.lives > 0 else "core dumped. no lives left."
	_fade_death(true)


func _on_player_respawned(_position: Vector3) -> void:
	_fade_death(false)


func _fade_death(on: bool) -> void:
	if _death_tween:
		_death_tween.kill()
	if on:
		_death.modulate.a = 0.0
		_death.visible = true
	_death_tween = create_tween().set_ignore_time_scale()
	_death_tween.tween_property(_death, ^"modulate:a", 1.0 if on else 0.0, death_fade_seconds)
	if not on:
		_death_tween.tween_callback(_death.hide)


func _on_checkpoint_reached(_id: StringName, _spawn: Transform3D) -> void:
	show_message("> checkpoint synced")


func _on_xp_changed(current: int, to_next: int, level: int) -> void:
	_xp.title = "LV%-2d XP" % level
	_xp.set_value(current, to_next)
	_xp.visible = true


func _on_level_up(new_level: int) -> void:
	show_message("> level up: v%d.0  [%s] spend the point" % [new_level, StatsHint.key_name()])


func _on_region_repaired(region_id: StringName) -> void:
	show_message("> %s repaired" % String(region_id).to_upper())


func _on_skill_unlocked(skill_id: StringName) -> void:
	var skill_name := String(skill_id)
	for i in Progression.skills.size():
		var skill: SkillData = Progression.skills[i]
		if skill.id == skill_id:
			skill_name = "%s [%d]" % [skill.display_name, i + 1]
	show_message("> new skill: %s" % skill_name)


func _on_takedown_started(takedown_name: String) -> void:
	show_message("> takedown.exe: %s" % takedown_name)


func _on_system_event_started(region_id: StringName, title: String) -> void:
	show_message("> ALERT: %s in %s" % [title, String(region_id).to_upper()])


func _on_system_event_finished(region_id: StringName) -> void:
	show_message("> %s stable again" % String(region_id).to_upper())


func _on_shard_collected(_region: StringName, count: int, total: int, line: String) -> void:
	if count == 0:
		return
	show_message("> shard %d/%d: %s" % [count, total, line])


func _on_clue_found(_id: StringName, text: String) -> void:
	show_message("> CLUE: %s" % text)
