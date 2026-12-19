class_name StatsHint
extends Label
## The HUD line under the XP bar that tells where the stats live (x 19 Dec 2026): "[Tab] stats"
## in a dim colour, and "[Tab] spend 2 stat points" blinking amber while level-up points wait
## (Progression.unspent_points). The Tab screen (7.5, y) is where they are spent; players did
## not find it, so the HUD now names its key. A perk pick waiting (PerkBook) comes first.

const DIM := Color(0.45, 0.6, 0.5, 1)
const ALERT := Color(1.0, 0.78, 0.25, 1)
## Blinks per second while points wait.
const BLINK := 1.5

var _time: float = 0.0


func _ready() -> void:
	add_theme_font_size_override(&"font_size", 14)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	Events.xp_changed.connect(func(_c: int, _n: int, _l: int) -> void: refresh())
	Events.level_up.connect(func(_l: int) -> void: refresh())
	Progression.stats.changed.connect(refresh)
	refresh()


## Rewrites the line from the points waiting now.
func refresh() -> void:
	var key := key_name()
	var points: int = Progression.unspent_points
	var perks := PerkBook.picks_owed(Progression.level)
	if perks > 0:
		var extra := ", %d point%s" % [points, "" if points == 1 else "s"] if points > 0 else ""
		text = "[%s] pick a perk%s" % [key, extra]
		add_theme_color_override(&"font_color", ALERT)
	elif points > 0:
		text = "[%s] spend %d stat point%s" % [key, points, "" if points == 1 else "s"]
		add_theme_color_override(&"font_color", ALERT)
	else:
		text = "[%s] stats" % key
		add_theme_color_override(&"font_color", DIM)
		modulate.a = 1.0
	set_process(points > 0 or perks > 0)


func _process(delta: float) -> void:
	_time += delta
	modulate.a = 0.55 + 0.45 * absf(cos(_time * PI * BLINK))


## The key bound to the Tab screen ("Tab" unless the player changed it).
static func key_name() -> String:
	for event in InputMap.action_get_events(&"open_progression"):
		var key := event as InputEventKey
		if key:
			var code := key.physical_keycode if key.physical_keycode else key.keycode
			return OS.get_keycode_string(code)
	return "Tab"
