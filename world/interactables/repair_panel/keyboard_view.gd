class_name KeyboardView
extends Control
## Draws a keyboard (KeyboardLayout) that fills this control: a case with a shadow, a dark
## plate, and keys made of two layers, a dark skirt (the key's side, seen more at the bottom)
## under a lighter cap with a lit top edge and its legend. A key's press (0-1) sinks the cap
## onto its skirt and lights it up. All sizes follow the key unit, so it scales with the panel.
## tap() plays a press: the cap goes down fast, stays a moment and springs back up.

@export var font: Font
## Control whose width the keyboard (case included) matches, e.g. the monitor. Empty: as
## wide as this control allows.
@export var width_from: Control
## The case around the keys (its corner radius and shadow are in pixels).
@export var case_style: StyleBoxFlat
@export var plate_color: Color = Color(0.035, 0.04, 0.037)
@export var skirt_color: Color = Color(0.06, 0.065, 0.062)
@export var cap_color: Color = Color(0.19, 0.2, 0.195)
@export var modifier_cap_color: Color = Color(0.13, 0.14, 0.135)
## The 1 px light along a cap's top edge.
@export var cap_edge_color: Color = Color(0.32, 0.34, 0.33)
@export var legend_color: Color = Color(0.78, 0.8, 0.78)
@export var shifted_legend_color: Color = Color(0.5, 0.53, 0.51)
## Esc's legend, the game's yellow.
@export var accent_legend_color: Color = Color(1.0, 0.82, 0.25)
## Colour a pressed cap and its legend move toward, and the glow around it.
@export var glow_color: Color = Color(0.55, 1.0, 0.5)

@export_group("Proportions")
## Case padding around the keys, in key units.
@export_range(0.0, 1.0, 0.05) var padding: float = 0.4
## Space between keys, in key units.
@export_range(0.0, 0.3, 0.01) var gap: float = 0.08
## Extra space under the function row, in key units.
@export_range(0.0, 1.0, 0.05) var function_gap: float = 0.3
## How much skirt shows under a resting cap, in key units (the depth).
@export_range(0.0, 0.4, 0.01) var depth: float = 0.16

@export_group("Press")
## Seconds a cap takes to go down, stays down, and takes to come back up.
@export_range(0.01, 0.3, 0.01) var down_time: float = 0.04
@export_range(0.0, 0.3, 0.01) var hold_time: float = 0.05
@export_range(0.01, 0.5, 0.01) var up_time: float = 0.12
## Extra seconds Shift stays down around a shifted character.
@export_range(0.0, 0.5, 0.01) var shift_hold: float = 0.1

## Press amount per key id, 0 (up) to 1 (down).
var press: Dictionary = {}

## Seconds since each moving key was tapped, and how long it stays fully down.
var _since: Dictionary = {}
var _hold: Dictionary = {}
var _skirt := StyleBoxFlat.new()
var _cap := StyleBoxFlat.new()


func _ready() -> void:
	resized.connect(queue_redraw)
	if width_from:
		width_from.resized.connect(queue_redraw)
	set_process(false)


## Presses the key that types `character` (" " space, "\n" Enter), with Shift if it needs it.
func tap(character: String) -> void:
	var key := KeyboardLayout.key_for(character)
	if key.id == "":
		return
	if key.shift:
		_start("shift", hold_time + shift_hold)
	_start(key.id, hold_time)


## Every key back up at once (the panel closed).
func release_all() -> void:
	_since.clear()
	_hold.clear()
	press.clear()
	set_process(false)
	queue_redraw()


func _start(id: String, hold: float) -> void:
	# A key still moving restarts from where it is, so fast repeats do not jump to the top.
	var now: float = press.get(id, 0.0)
	_since[id] = now * down_time
	_hold[id] = hold
	set_process(true)


func _process(delta: float) -> void:
	for id in _since.keys():
		var t: float = _since[id] + delta
		_since[id] = t
		var value := _press_at(t, _hold[id])
		if value <= 0.0:
			_since.erase(id)
			_hold.erase(id)
			press.erase(id)
		else:
			press[id] = value
	if _since.is_empty():
		set_process(false)
	queue_redraw()


## How far down a key is `t` seconds after its tap: down, held, then back up.
func _press_at(t: float, hold: float) -> float:
	if t < down_time:
		return t / down_time
	t -= down_time
	if t < hold:
		return 1.0
	return 1.0 - (t - hold) / up_time


## The key unit in pixels that makes the whole keyboard fit this control.
func unit() -> float:
	var rows := KeyboardLayout.ROWS.size()
	var w := KeyboardLayout.WIDTH + padding * 2.0
	var h := rows + function_gap + padding * 2.0
	var width := minf(width_from.size.x, size.x) if width_from else size.x
	return maxf(minf(width / w, size.y / h), 1.0)


func _draw() -> void:
	var u := unit()
	var rows := KeyboardLayout.ROWS.size()
	var board := Vector2(KeyboardLayout.WIDTH, rows + function_gap) * u
	var origin := (size - board) * 0.5
	var pad := padding * u
	if case_style:
		draw_style_box(case_style, Rect2(origin - Vector2(pad, pad), board + Vector2(pad, pad) * 2.0))
	draw_rect(Rect2(origin - Vector2(gap, gap) * u, board + Vector2(gap, gap) * u * 2.0), plate_color)
	_skirt.set_corner_radius_all(int(u * 0.12))
	_cap.set_corner_radius_all(int(u * 0.1))
	var y := origin.y
	for r in rows:
		var x := origin.x
		for key in KeyboardLayout.ROWS[r]:
			var width: float = key[3] * u
			if key[0] != "":
				_draw_key(key, Rect2(x, y, width - gap * u, u - gap * u), u)
			x += width
		y += u + (function_gap * u if r == 0 else 0.0)


func _draw_key(key: Array, rect: Rect2, u: float) -> void:
	var id: String = key[0]
	var down: float = press.get(id, 0.0)
	var modifier := KeyboardLayout.MODIFIERS.has(id)
	if down > 0.0:
		draw_rect(rect.grow(u * 0.06 * down), Color(glow_color, 0.18 * down))
	_skirt.bg_color = skirt_color
	draw_style_box(_skirt, rect)
	# Resting: a thin side all round and a deeper one at the bottom. Pressed: the cap sinks.
	var side := u * 0.07
	var sink := depth * u * down
	var cap := Rect2(rect.position + Vector2(side, side * 0.6 + sink),
			rect.size - Vector2(side * 2.0, side * 0.6 + depth * u))
	var base := modifier_cap_color if modifier else cap_color
	_cap.bg_color = base.lerp(glow_color, 0.35 * down)
	_cap.border_width_top = 1
	_cap.border_color = cap_edge_color.lerp(glow_color, 0.5 * down)
	draw_style_box(_cap, cap)
	_draw_legend(key, cap, u, down)


func _draw_legend(key: Array, cap: Rect2, u: float, down: float) -> void:
	# Too small to read (no layout yet): drawing a 0 px font only gives errors.
	if font == null or key[1] == "" or u < 12.0:
		return
	var color := accent_legend_color if key[0] == "esc" else legend_color
	color = color.lerp(Color.WHITE, 0.6 * down)
	var text: String = key[1]
	var big := text.length() == 1
	var font_size := int(u * (0.42 if big else 0.27))
	if key[2] != "":
		# Shifted symbol above, main legend below, like a real number key.
		var small := int(u * 0.28)
		draw_string(font, cap.position + Vector2(0, cap.size.y * 0.42), key[2],
				HORIZONTAL_ALIGNMENT_CENTER, cap.size.x, small, shifted_legend_color.lerp(color, down))
		draw_string(font, cap.position + Vector2(0, cap.size.y * 0.86), text,
				HORIZONTAL_ALIGNMENT_CENTER, cap.size.x, int(u * 0.34), color)
		return
	var baseline := cap.position.y + (cap.size.y + font.get_ascent(font_size) - font.get_descent(font_size)) * 0.5
	draw_string(font, Vector2(cap.position.x, baseline), text,
			HORIZONTAL_ALIGNMENT_CENTER, cap.size.x, font_size, color)
