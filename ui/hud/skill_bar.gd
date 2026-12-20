class_name SkillBar
extends HBoxContainer
## The HUD's skill strip (8.2, skills 1-5): one terminal-style slot per skill, bottom
## centre. A slot reads `[4 ----]` while locked, `[4 FIREWALL]` when ready and
## `[4 FIREWALL 9.8]` while cooling down. Driven by signals only: Events.skill_unlocked
## opens a slot, Events.skill_cooldown_started starts its countdown, Events.skill_ready
## ends it. Between those the countdown runs here on game time (pause and slow motion
## stretch it the same way they stretch PlayerSkills' own cooldown), and skill_ready
## snaps the slot back so the two never drift apart.
## The slot order and names come from Progression.skills, read once at start, together
## with which skills are already unlocked (a run that kept its progress).
## The last slot is the repair strike (F, x 19 Dec 2026): `[F REPAIR]` when ready,
## `[F REPAIR 7.4]` while cooling down, `[F REPAIR ...]` during the windup. It reads the
## player's RepairStrike each frame (its cooldown has no start signal on the bus).

@export var ready_colour: Color = Color(0.72, 0.92, 0.74)
@export var cooling_colour: Color = Color(0.45, 0.55, 0.48)
@export var locked_colour: Color = Color(0.32, 0.36, 0.34)
@export var font_size: int = 16

var _skills: Array[SkillData] = []
var _labels: Array[Label] = []
var _unlocked: Dictionary[StringName, bool] = {}
## Seconds left per cooling skill id.
var _left: Dictionary[StringName, float] = {}
var _repair_label: Label
var _repair: RepairStrike
## The repair key as the controls list names it, read once (rebinding needs a restart).
var _repair_key: String


func _ready() -> void:
	set_process(false)
	_skills = Progression.skills
	for i in _skills.size():
		var label := Label.new()
		label.add_theme_font_size_override(&"font_size", font_size)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(label)
		_labels.append(label)
		_unlocked[_skills[i].id] = Progression.is_skill_unlocked(_skills[i])
		_redraw(i)
	_repair_key = ControlsList.action_keys(&"repair")
	_repair_label = Label.new()
	_repair_label.add_theme_font_size_override(&"font_size", font_size)
	_repair_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_repair_label)
	_redraw_repair()
	Events.skill_unlocked.connect(_on_skill_unlocked)
	Events.skill_cooldown_started.connect(_on_cooldown_started)
	Events.skill_ready.connect(_on_skill_ready)


## The text slot `index` shows now (tests read this).
func slot_text(index: int) -> String:
	return _labels[index].text


## The repair strike slot's text (tests read this).
func repair_text() -> String:
	return _repair_label.text


func _physics_process(_delta: float) -> void:
	_redraw_repair()


## Finds the player's RepairStrike once it exists, then shows its state. The label only
## changes when the shown text does (a relayout every frame slowed the HUD down).
func _redraw_repair() -> void:
	if _repair == null or not is_instance_valid(_repair):
		var player := get_tree().get_first_node_in_group(&"player")
		_repair = player.get_node_or_null(^"RepairStrike") as RepairStrike if player else null
	var left := _repair.cooldown_left() if _repair else 0.0
	var text := "[%s REPAIR]" % _repair_key
	var colour := ready_colour
	if _repair and _repair.is_winding():
		text = "[%s REPAIR ...]" % _repair_key
	elif left > 0.0:
		text = "[%s REPAIR %.1f]" % [_repair_key, left]
		colour = cooling_colour
	if text == _repair_label.text:
		return
	_repair_label.text = text
	_repair_label.add_theme_color_override(&"font_color", colour)


func _process(delta: float) -> void:
	for id: StringName in _left.keys():
		_left[id] = maxf(_left[id] - delta, 0.0)
		_redraw(_index_of(id))


func _on_skill_unlocked(skill_id: StringName) -> void:
	_unlocked[skill_id] = true
	_redraw(_index_of(skill_id))


func _on_cooldown_started(skill_id: StringName, seconds: float) -> void:
	_left[skill_id] = seconds
	_unlocked[skill_id] = true  # it fired, so it is open (the message may still be on its way)
	set_process(true)
	_redraw(_index_of(skill_id))


func _on_skill_ready(skill_id: StringName) -> void:
	_left.erase(skill_id)
	if _left.is_empty():
		set_process(false)
	_redraw(_index_of(skill_id))
	var i := _index_of(skill_id)
	if i >= 0:  # a short blink: ready again
		_labels[i].modulate = Color(2.0, 2.0, 2.0)
		create_tween().tween_property(_labels[i], ^"modulate", Color.WHITE, 0.3)


func _index_of(skill_id: StringName) -> int:
	for i in _skills.size():
		if _skills[i].id == skill_id:
			return i
	return -1


func _redraw(i: int) -> void:
	if i < 0:
		return
	var skill := _skills[i]
	var label := _labels[i]
	var key := i + 1
	if not _unlocked.get(skill.id, false):
		label.text = "[%d ----]" % key
		label.add_theme_color_override(&"font_color", locked_colour)
	elif _left.has(skill.id):
		label.text = "[%d %s %.1f]" % [key, skill.display_name.to_upper(), _left[skill.id]]
		label.add_theme_color_override(&"font_color", cooling_colour)
	else:
		label.text = "[%d %s]" % [key, skill.display_name.to_upper()]
		label.add_theme_color_override(&"font_color", ready_colour)
