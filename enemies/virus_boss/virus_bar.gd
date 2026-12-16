class_name VirusBar
extends CanvasLayer
## The boss bar at the top of the screen while the Virus fight runs (9.3): name, HP, phase and
## what the Virus has learned ("virus learned: CABLE"), so the adaptation can be seen and
## explained in the demo. With the F1 debug view on it also shows the counts behind it.
## Built in code, updated only when a signal fires. Layer 14: above the ASCII filter (10),
## under the enemy bars (15).

@export var boss: VirusBoss
## HUD names of the weapons the Virus can learn.
@export var weapon_names: Dictionary[StringName, String] = {
	&"kill_blade": "BLADE", &"data_cable": "CABLE", &"fetch_hook": "HOOK", &"format_hammer": "HAMMER",
}
@export var theme: Theme
@export var learned_colour: Color = Color(1.0, 0.35, 0.8)
@export var calm_colour: Color = Color(0.72, 0.92, 0.74)

var hp_bar: AsciiBar
var info: Label
var debug_info: Label


func _ready() -> void:
	layer = 14
	visible = false
	_build()
	# The boss's own @onready parts are set after this child's _ready.
	if not boss.is_node_ready():
		await boss.ready
	boss.fight_started.connect(_on_fight_started)
	boss.defeated.connect(hide)
	boss.state_machine.state_changed.connect(_on_state_changed)
	boss.health.damaged.connect(_on_hp)
	boss.health.healed.connect(_on_hp)
	boss.phases.phase_changed.connect(_refresh.unbind(1))
	boss.habits.counts_changed.connect(_refresh)
	boss.hurtbox.resisted.connect(_on_resisted)
	boss.habits.forgotten.connect(_on_forgotten)
	DebugAI.level_changed.connect(_refresh.unbind(1))


## The line under the HP bar, e.g. "PHASE 2/3   virus learned: CABLE + dodge LEFT".
func learned_text() -> String:
	var parts: Array[String] = []
	if not boss.habits.learned_weapon.is_empty():
		parts.append(weapon_names.get(boss.habits.learned_weapon, String(boss.habits.learned_weapon).to_upper()))
	if not boss.habits.learned_dodge.is_empty():
		parts.append("dodge " + String(boss.habits.learned_dodge).to_upper())
	var learned := "virus learned: " + " + ".join(parts) if not parts.is_empty() else "virus is learning..."
	return "PHASE %d/%d   %s" % [boss.phases.phase, boss.phases.last_phase(), learned]


## F1: the recent hits and dodges the learning is based on.
func debug_text() -> String:
	var h := boss.habits
	var weapons: Array[String] = []
	for id: StringName in weapon_names:
		weapons.append("%s %d" % [weapon_names[id].to_lower(), h.count_of(h.weapon_log, id)])
	var sides: Array[String] = []
	for side in VirusHabits.SIDES:
		sides.append("%s %d" % [side, h.count_of(h.dodge_log, side)])
	return "last %d hits: %s\nlast %d dodges: %s" % [h.weapon_window, ", ".join(weapons),
		h.dodge_window, ", ".join(sides)]


func _build() -> void:
	var box := VBoxContainer.new()
	box.theme = theme
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	box.offset_top = 24.0
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.alignment = BoxContainer.ALIGNMENT_BEGIN
	add_child(box)
	hp_bar = AsciiBar.new()
	hp_bar.title = "VIRUS"
	hp_bar.cells = 40
	hp_bar.colour = learned_colour
	hp_bar.low_ratio = 0.0
	hp_bar.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(hp_bar)
	info = _label(box, 18)
	debug_info = _label(box, 14)


func _label(parent: Control, size: int) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override(&"font_size", size)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label


func _refresh() -> void:
	info.text = learned_text()
	var learned := not boss.habits.learned_weapon.is_empty() or not boss.habits.learned_dodge.is_empty()
	info.add_theme_color_override(&"font_color", learned_colour if learned else calm_colour)
	debug_info.visible = DebugAI.shows_labels()
	if debug_info.visible:
		debug_info.text = debug_text()


func _on_fight_started() -> void:
	visible = true
	_on_hp(boss.health.current_hp, boss.health.max_hp)
	_refresh()


func _on_state_changed(_from: StringName, to: StringName) -> void:
	if to == &"Dormant":
		visible = false


func _on_hp(current_hp: int, max_hp: int) -> void:
	hp_bar.set_value(current_hp, max_hp)


func _on_resisted(_weapon_id: StringName) -> void:
	info.modulate = Color(2.0, 2.0, 2.0)
	create_tween().tween_property(info, ^"modulate", Color.WHITE, 0.25)


## The antivirus signature ran: say so until the Virus learns something new.
func _on_forgotten() -> void:
	info.text = "PHASE %d/%d   antivirus: the virus forgot everything" % [boss.phases.phase, boss.phases.last_phase()]
	info.add_theme_color_override(&"font_color", calm_colour)
	info.modulate = Color(2.0, 2.0, 2.0)
	create_tween().tween_property(info, ^"modulate", Color.WHITE, 0.6)
