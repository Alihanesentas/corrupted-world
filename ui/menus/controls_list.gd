class_name ControlsList
extends Label
## Controls screen text (8.4), read from the Input Map, so it never goes out of
## date when a key changes in project.godot. One line per entry: what it does,
## then the keys/buttons of its actions.

## Rows in order: label -> actions shown together (e.g. the four move keys).
@export var rows: Array[PackedStringArray] = [
	PackedStringArray(["move", "move_forward", "move_left", "move_back", "move_right"]),
	PackedStringArray(["jump", "jump"]),
	PackedStringArray(["dodge", "dodge"]),
	PackedStringArray(["light attack / left slot", "attack_light"]),
	PackedStringArray(["heavy attack / right slot", "attack_heavy"]),
	PackedStringArray(["repair strike", "repair"]),
	PackedStringArray(["interact", "interact"]),
	PackedStringArray(["skills", "skill_1", "skill_2", "skill_3", "skill_4", "skill_5"]),
	PackedStringArray(["inventory", "inventory"]),
	PackedStringArray(["map", "open_map"]),
	PackedStringArray(["zoom", "zoom_in", "zoom_out"]),
	PackedStringArray(["pause", "pause"]),
]
## Width of the label column in characters.
@export var label_width: int = 28


func _ready() -> void:
	refresh()


func refresh() -> void:
	var lines: PackedStringArray = []
	for row in rows:
		if row.size() < 2:
			continue
		var keys: PackedStringArray = []
		for i in range(1, row.size()):
			keys.append(action_keys(row[i]))
		lines.append("%-*s %s" % [label_width, row[0], " ".join(keys)])
	text = "\n".join(lines)


## The keys and buttons bound to an action, e.g. "Space" or "LMB", joined by "/".
static func action_keys(action: StringName) -> String:
	if not InputMap.has_action(action):
		return "-"
	var names: PackedStringArray = []
	for event in InputMap.action_get_events(action):
		var name := event_name(event)
		if name != "" and not names.has(name):
			names.append(name)
	return "/".join(names) if not names.is_empty() else "-"


static func event_name(event: InputEvent) -> String:
	var key := event as InputEventKey
	if key:
		# The map stores physical keys (position on a US layout; WASD, E, I sit the
		# same on a Turkish Q keyboard).
		return key.as_text_keycode() if key.keycode != KEY_NONE else key.as_text_physical_keycode()
	var mouse := event as InputEventMouseButton
	if mouse:
		match mouse.button_index:
			MOUSE_BUTTON_LEFT: return "LMB"
			MOUSE_BUTTON_RIGHT: return "RMB"
			MOUSE_BUTTON_MIDDLE: return "MMB"
			MOUSE_BUTTON_WHEEL_UP: return "Wheel up"
			MOUSE_BUTTON_WHEEL_DOWN: return "Wheel down"
		return "Mouse %d" % mouse.button_index
	return ""  # gamepad and others are not listed yet
