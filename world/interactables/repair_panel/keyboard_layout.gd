class_name KeyboardLayout
extends RefCounted
## A full-size ANSI keyboard's main block as data: rows of keys with widths in key units (u),
## 15 u wide. Each key: id (what key_for() returns), legend, optional shifted legend, width.
## A key with an empty id is a gap.

const WIDTH := 15.0

const ROWS: Array = [
	[["esc", "Esc", "", 1.0], ["", "", "", 1.0],
	 ["f1", "F1", "", 1.0], ["f2", "F2", "", 1.0], ["f3", "F3", "", 1.0], ["f4", "F4", "", 1.0],
	 ["", "", "", 0.5],
	 ["f5", "F5", "", 1.0], ["f6", "F6", "", 1.0], ["f7", "F7", "", 1.0], ["f8", "F8", "", 1.0],
	 ["", "", "", 0.5],
	 ["f9", "F9", "", 1.0], ["f10", "F10", "", 1.0], ["f11", "F11", "", 1.0], ["f12", "F12", "", 1.0]],
	[["`", "`", "~", 1.0], ["1", "1", "!", 1.0], ["2", "2", "@", 1.0], ["3", "3", "#", 1.0],
	 ["4", "4", "$", 1.0], ["5", "5", "%", 1.0], ["6", "6", "^", 1.0], ["7", "7", "&", 1.0],
	 ["8", "8", "*", 1.0], ["9", "9", "(", 1.0], ["0", "0", ")", 1.0], ["-", "-", "_", 1.0],
	 ["=", "=", "+", 1.0], ["backspace", "Backspace", "", 2.0]],
	[["tab", "Tab", "", 1.5], ["q", "Q", "", 1.0], ["w", "W", "", 1.0], ["e", "E", "", 1.0],
	 ["r", "R", "", 1.0], ["t", "T", "", 1.0], ["y", "Y", "", 1.0], ["u", "U", "", 1.0],
	 ["i", "I", "", 1.0], ["o", "O", "", 1.0], ["p", "P", "", 1.0], ["[", "[", "{", 1.0],
	 ["]", "]", "}", 1.0], ["\\", "\\", "|", 1.5]],
	[["caps", "Caps", "", 1.75], ["a", "A", "", 1.0], ["s", "S", "", 1.0], ["d", "D", "", 1.0],
	 ["f", "F", "", 1.0], ["g", "G", "", 1.0], ["h", "H", "", 1.0], ["j", "J", "", 1.0],
	 ["k", "K", "", 1.0], ["l", "L", "", 1.0], [";", ";", ":", 1.0], ["'", "'", "\"", 1.0],
	 ["enter", "Enter", "", 2.25]],
	[["shift", "Shift", "", 2.25], ["z", "Z", "", 1.0], ["x", "X", "", 1.0], ["c", "C", "", 1.0],
	 ["v", "V", "", 1.0], ["b", "B", "", 1.0], ["n", "N", "", 1.0], ["m", "M", "", 1.0],
	 [",", ",", "<", 1.0], [".", ".", ">", 1.0], ["/", "/", "?", 1.0],
	 ["rshift", "Shift", "", 2.75]],
	[["ctrl", "Ctrl", "", 1.25], ["win", "Win", "", 1.25], ["alt", "Alt", "", 1.25],
	 ["space", "", "", 6.25], ["ralt", "Alt", "", 1.25], ["rwin", "Win", "", 1.25],
	 ["menu", "Menu", "", 1.25], ["rctrl", "Ctrl", "", 1.25]],
]

## Keys drawn in the darker modifier colour.
const MODIFIERS: Array[String] = [
	"esc", "backspace", "tab", "caps", "enter", "shift", "rshift",
	"ctrl", "win", "alt", "ralt", "rwin", "menu", "rctrl",
]


## The key that types `character`: {id, shift}. Unknown characters give an empty id.
static func key_for(character: String) -> Dictionary:
	if character == " ":
		return {"id": "space", "shift": false}
	if character == "\n":
		return {"id": "enter", "shift": false}
	var lower := character.to_lower()
	for row in ROWS:
		for key in row:
			if key[0] == "" or key[0].length() > 1:
				continue
			if key[0] == lower:
				return {"id": key[0], "shift": character != lower}
			if key[2] == character:
				return {"id": key[0], "shift": true}
	return {"id": "", "shift": false}
