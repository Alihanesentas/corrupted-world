class_name ProgressionScreen
extends CanvasLayer
## Tab screen (7.5): level, XP, the three stats with a way to spend stat points, and the
## skill and combo lists. A 2D layer above the ASCII frame, so it stays readable with F2 on.
## open_progression (Tab) opens and closes it, pause (Esc) closes it. The game pauses
## while it is open, like the inventory; it does not open over another paused screen,
## outside PLAYING or while the player is dead.
## Points are placed in a PointDraft first and can be taken back; Apply spends them through
## Progression and they are final. Closing without Apply throws the draft away and the
## next opening says so ("unsaved").

signal opened
signal closed
## Apply spent `count` points.
signal applied(count: int)

## Cells of the XP bar.
@export var xp_cells: int = 20

@onready var _points: Label = %Points
@onready var _level: Label = %Level
@onready var _xp: Label = %Xp
@onready var _rows: Array[StatRow] = [%IntegrityRow, %PowerRow, %ClockRow]
@onready var _skills: SkillList = %Skills
@onready var _combos: ComboList = %Combos
## Perk offers and taken perks (x, 19 Dec 2026). Optional, so older copies of the scene work.
@onready var _perks: PerkList = get_node_or_null(^"%Perks") as PerkList
@onready var _warning: Label = %Warning
@onready var _hint: Label = %Hint
@onready var _apply: Button = %Apply

var draft := PointDraft.new()
var _selected: int = 0
## Points thrown away by the last close without Apply (shown on the next opening).
var _discarded: int = 0
## A one-off message ("no points left"), cleared by the next action.
var _notice: String = ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	GameState.state_changed.connect(_on_state_changed)
	# Only signals change the text; the screen never polls Progression per frame.
	Progression.stats.changed.connect(_refresh)
	Events.xp_changed.connect(_refresh.unbind(3))
	Events.level_up.connect(_refresh.unbind(1))
	Events.skill_unlocked.connect(func(_id: StringName) -> void: _refresh())
	for row in _rows:
		row.add_requested.connect(func(r: StatRow) -> void: add_point(r.stat))
		row.remove_requested.connect(func(r: StatRow) -> void: remove_point(r.stat))
		row.hovered.connect(func(r: StatRow) -> void: select(_rows.find(r)))
	_apply.pressed.connect(apply)
	_hint.text = "[%s/%s] select  [%s/%s] -/+  [Enter] apply  [%s] close" % [
		ControlsList.action_keys(&"move_forward"), ControlsList.action_keys(&"move_back"),
		ControlsList.action_keys(&"move_left"), ControlsList.action_keys(&"move_right"),
		ControlsList.action_keys(&"open_progression")]


## _input, not _unhandled_input: Tab is also ui_focus_next, and the GUI would take it first.
## Esc is taken here too, before GameState turns it into the pause menu.
func _input(event: InputEvent) -> void:
	if event.is_action_pressed(&"open_progression"):
		if visible:
			close()
			get_viewport().set_input_as_handled()
		elif open():
			get_viewport().set_input_as_handled()
		return
	if not visible:
		return
	if event.is_action_pressed(&"pause"):
		close()
	elif _perk_key(event) >= 0:
		pick_perk(_perk_key(event))
	elif event.is_action_pressed(&"move_forward") or event.is_action_pressed(&"ui_up"):
		select(_selected - 1)
	elif event.is_action_pressed(&"move_back") or event.is_action_pressed(&"ui_down"):
		select(_selected + 1)
	elif event.is_action_pressed(&"move_right") or event.is_action_pressed(&"ui_right"):
		add_point(_rows[_selected].stat)
	elif event.is_action_pressed(&"move_left") or event.is_action_pressed(&"ui_left"):
		remove_point(_rows[_selected].stat)
	elif event.is_action_pressed(&"ui_accept"):
		apply()
	else:
		return
	get_viewport().set_input_as_handled()


## Opens the screen and pauses the game. False when it may not open now.
func open() -> bool:
	if visible or not can_open():
		return false
	visible = true
	get_tree().paused = true
	_selected = 0
	_notice = ""
	_refresh()
	opened.emit()
	return true


## Closes the screen and lets the game run again. Points not applied are dropped.
func close() -> void:
	if not visible:
		return
	_drop_draft()
	visible = false
	get_tree().paused = false
	closed.emit()


func is_open() -> bool:
	return visible


## Only in PLAYING, not over another screen that paused the game (pause menu, inventory)
## and not while the player is dead or missing.
func can_open() -> bool:
	if GameState.current != GameState.Phase.PLAYING or get_tree().paused:
		return false
	var player := get_tree().get_first_node_in_group(&"player") as Player
	return player != null and not player.health.is_dead()


## Takes the perk at `slot` of the current offer (0-2). False when no pick is owed.
func pick_perk(slot: int) -> bool:
	var offers := PerkBook.offers()
	if slot < 0 or slot >= offers.size() or not PerkBook.pick(offers[slot].id, Progression.level):
		return false
	Progression.stats.emit_changed()  # the player's speed and attack speed re-read the perks
	UiSfx.play(&"ok")
	_notice = "perk: %s" % offers[slot].display_name
	_refresh()
	return true


## 0-2 when `event` is one of the skill keys 1-3 and a perk pick is owed; -1 otherwise.
func _perk_key(event: InputEvent) -> int:
	if PerkBook.picks_owed(Progression.level) <= 0:
		return -1
	for i in 3:
		if event.is_action_pressed(StringName("skill_%d" % (i + 1))):
			return i
	return -1


## Moves the cursor to row `index` (wraps around).
func select(index: int) -> void:
	_selected = wrapi(index, 0, _rows.size())
	_refresh()


## Places one point on `stat`. False (and "no points left") when none is free.
func add_point(stat: StatBlock.Stat) -> bool:
	var ok := draft.add(stat, Progression.unspent_points)
	_notice = "" if ok else "no points left"
	if ok:
		_discarded = 0
	_refresh()
	return ok


## Takes back one placed point. False when nothing is placed on `stat`.
func remove_point(stat: StatBlock.Stat) -> bool:
	var ok := draft.remove(stat)
	_notice = ""
	_refresh()
	return ok


## Spends the placed points; from here they are final. Returns how many were spent.
func apply() -> int:
	if draft.is_empty():
		return 0
	_notice = ""
	var spent := draft.apply(Progression)
	_refresh()
	applied.emit(spent)
	return spent


## Level, XP, points, stat rows and the warning line. Skipped while hidden.
func _refresh() -> void:
	if not visible:
		return
	_level.text = "LV %d" % Progression.level
	var to_next := Progression.xp_to_next()
	_xp.text = "XP %s %d/%d" % [AsciiBar.bar_text(Progression.xp, to_next, xp_cells), Progression.xp, to_next]
	var free := Progression.unspent_points - draft.total()
	_points.text = "POINTS %d" % free
	for i in _rows.size():
		var row := _rows[i]
		row.show_values(Progression.stats, draft.count(row.stat), i == _selected, free > 0)
	_apply.disabled = draft.is_empty()
	_skills.show_skills(Progression.skills)
	_combos.refresh()
	if _perks:
		_perks.refresh(Progression.level)
	_warning.text = _warning_text()
	_warning.visible = not _warning.text.is_empty()


func _warning_text() -> String:
	if not _notice.is_empty():
		return _notice
	if not draft.is_empty():
		return "unsaved: %d point(s) placed, [Enter] to apply" % draft.total()
	if _discarded > 0:
		return "unsaved: %d point(s) were not applied and went back to POINTS" % _discarded
	return ""


## Throws the draft away and remembers how many points it held, for the next opening.
func _drop_draft() -> void:
	_discarded = draft.total()
	draft.clear()


## A new phase (menu, victory, restart) never leaves the screen open over it.
func _on_state_changed(_previous: GameState.Phase, current: GameState.Phase) -> void:
	if visible and current != GameState.Phase.PLAYING:
		_drop_draft()
		visible = false
		closed.emit()
