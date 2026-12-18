class_name ControlsList
extends Label
## Controls screen text (8.4), read from the Input Map, so it never goes out of
## date when a key changes in project.godot. A header, then one line per entry:
## what it does, its keyboard/mouse keys, then its gamepad buttons (side by side,
## decided 18 Dec 2026, x). The four move axes of one stick show as "L stick".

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
	PackedStringArray(["skills / stats", "open_progression"]),
	PackedStringArray(["map", "open_map"]),
	PackedStringArray(["zoom", "zoom_in", "zoom_out"]),
	PackedStringArray(["pause", "pause"]),
]
## Width of the label column in characters.
@export var label_width: int = 28
## Width of the keyboard column in characters.
@export var keys_width: int = 26


func _ready() -> void:
	refresh()


func refresh() -> void:
	var lines: PackedStringArray = []
	lines.append("%-*s %-*s %s" % [label_width, "", keys_width, "keyboard", "gamepad"])
	for row in rows:
		if row.size() < 2:
			continue
		var keys: PackedStringArray = []
		var pads: PackedStringArray = []
		for i in range(1, row.size()):
			keys.append(action_keys(row[i]))
			var pad := pad_keys(row[i])
			if pad != "-" and not pads.has(pad):
				pads.append(pad)
		lines.append("%-*s %-*s %s" % [label_width, row[0], keys_width, " ".join(keys), _merge_stick(pads)])
	text = "\n".join(lines)


## The keys and buttons bound to an action, e.g. "Space" or "LMB", joined by "/".
## Keyboard and mouse only: the in-world prompts ("[E] interact") use this too.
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
	return ""  # gamepad: see pad_keys


## The gamepad buttons/sticks bound to an action (Xbox names), or "-".
static func pad_keys(action: StringName) -> String:
	if not InputMap.has_action(action):
		return "-"
	var names: PackedStringArray = []
	for event in InputMap.action_get_events(action):
		var name := pad_name(event)
		if name != "" and not names.has(name):
			names.append(name)
	return "/".join(names) if not names.is_empty() else "-"


static func pad_name(event: InputEvent) -> String:
	var button := event as InputEventJoypadButton
	if button:
		match button.button_index:
			JOY_BUTTON_A: return "A"
			JOY_BUTTON_B: return "B"
			JOY_BUTTON_X: return "X"
			JOY_BUTTON_Y: return "Y"
			JOY_BUTTON_BACK: return "Back"
			JOY_BUTTON_START: return "Start"
			JOY_BUTTON_LEFT_STICK: return "L3"
			JOY_BUTTON_RIGHT_STICK: return "R3"
			JOY_BUTTON_LEFT_SHOULDER: return "LB"
			JOY_BUTTON_RIGHT_SHOULDER: return "RB"
			JOY_BUTTON_DPAD_UP: return "D-pad up"
			JOY_BUTTON_DPAD_DOWN: return "D-pad down"
			JOY_BUTTON_DPAD_LEFT: return "D-pad left"
			JOY_BUTTON_DPAD_RIGHT: return "D-pad right"
		return "Button %d" % button.button_index
	var motion := event as InputEventJoypadMotion
	if motion:
		var up_left := motion.axis_value < 0.0
		match motion.axis:
			JOY_AXIS_LEFT_X: return "L stick " + ("left" if up_left else "right")
			JOY_AXIS_LEFT_Y: return "L stick " + ("up" if up_left else "down")
			JOY_AXIS_RIGHT_X: return "R stick " + ("left" if up_left else "right")
			JOY_AXIS_RIGHT_Y: return "R stick " + ("up" if up_left else "down")
			JOY_AXIS_TRIGGER_LEFT: return "LT"
			JOY_AXIS_TRIGGER_RIGHT: return "RT"
		return "Axis %d" % motion.axis
	return ""


## "L stick up L stick left ..." -> "L stick" when a row lists one stick's four directions.
static func _merge_stick(pads: PackedStringArray) -> String:
	if pads.is_empty():
		return "-"
	var stick := pads[0].get_slice(" ", 0) + " stick"
	if pads.size() == 4:
		var same := true
		for pad in pads:
			same = same and pad.begins_with(stick)
		if same:
			return stick
	return " ".join(pads)
