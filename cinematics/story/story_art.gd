class_name StoryArt
extends RefCounted
## The moving ASCII drawings of the story reels (x 23 Dec 2026, decision 3a: 2D ASCII panels,
## frame by frame like a comic). `render(scene, t)` draws one frame of a scene on a WIDTH x
## HEIGHT character grid, with t running from 0 to 1 over the panel. Every scene is a small
## function that places boxes and text and moves them with t; nothing is random per frame, so
## the same t always gives the same picture (tests and pauses stay steady).
## A new drawing: a new `_scene_<name>` function and its name in SCENES.

const WIDTH := 72
const HEIGHT := 22
const SCENES: Array[StringName] = [
	&"monitor", &"system", &"mail", &"open", &"spread", &"leak", &"cut", &"full", &"dark",
	&"birth", &"title", &"shatter", &"heal", &"wake", &"learned", &"continued",
]
const NOISE := "#%@&$!?*+=<>/\\"

## The virus, as the reels draw it (the boss is virusd).
const VIRUS: Array[String] = [
	"   \\  |  /   ",
	"  .-'\"\"\"'-.  ",
	" -| (@ @) |- ",
	"  '-.___.-'  ",
	"   /  |  \\   ",
]
## repair.exe: the player, a small program with a blade and a data cable.
const REPAIR: Array[String] = [
	"         .---.",
	"         |o_o|",
	"         '-+-'",
	"  <====[==/|\\",
	"          | |  \\~~~~~~o",
	"         /   \\",
	"        /     \\",
]
const ENVELOPE: Array[String] = [
	"+---------+",
	"|\\       /|",
	"| \\     / |",
	"|  '-.-'  |",
	"+---------+",
]
const ENVELOPE_OPEN: Array[String] = [
	"    / \\    ",
	"   /   \\   ",
	"+---------+",
	"|         |",
	"+---------+",
]
const PROCESSES: Array[String] = [
	"[ ok ] memoryd    remembering", "[ ok ] netd        talking",
	"[ ok ] storaged    keeping", "[ ok ] cored       holding", "[ ok ] clockd      ticking",
	"[ ok ] fsck /dev/disk0", "[ ok ] 4096 programs running", "[ ok ] all sectors clean",
]


## One frame of `scene` at t (0..1). `extra` feeds scenes that show outside text (learned).
static func render(scene: StringName, t: float, extra: PackedStringArray = []) -> String:
	var c := Canvas.new()
	t = clampf(t, 0.0, 1.0)
	match scene:
		&"monitor": _monitor(c, 18, 1, t, false)
		&"system": _system(c, t, 0.0, false)
		&"mail": _mail(c, t)
		&"open": _open(c, t)
		&"spread": _system(c, t, t, true)
		&"leak": _leak(c, t)
		&"cut": _cut(c, t)
		&"full": _full(c, t)
		&"dark": _dark(c, t)
		&"birth": _birth(c, t)
		&"title": _title(c, t, "S Y S T E M   O F   A   D O W N", "restore the system")
		&"shatter": _shatter(c, t)
		&"heal": _system(c, t, clampf(1.0 - t * 1.3, 0.0, 1.0), false)
		&"wake": _monitor(c, 18, 1, t, true)
		&"learned": _learned(c, t, extra)
		&"continued": _continued(c, t)
	return c.text()


## Same picture with a share of its characters swapped for noise (the screen flicker).
static func glitched(frame: String, amount: float, tick: int) -> String:
	if amount <= 0.0:
		return frame
	var out := frame
	for i in out.length():
		var ch := out[i]
		if ch != "\n" and _hash(i, tick, 7) < amount * 0.25:
			out[i] = _noise(i, tick)
	return out


static func _monitor(c: Canvas, x: int, y: int, t: float, waking: bool) -> void:
	var w := 36
	var h := 14
	c.box(x, y, w, h)
	c.put(x + w / 2 - 6, y + h, "___|____|___")
	var rows := h - 2
	if not waking:
		var start := int(t * 14.0)
		for r in rows - 1:
			c.put(x + 2, y + 1 + r, PROCESSES[(start + r) % PROCESSES.size()].substr(0, w - 4))
		c.put(x + 2, y + rows, "> " + ("_" if int(t * 12.0) % 2 == 0 else " "))
		return
	var lines: Array[String] = []
	lines.append("press any key" + ("_" if int(t * 10.0) % 2 == 0 and t < 0.4 else ""))
	if t >= 0.4:
		lines.append("> key pressed")
	if t >= 0.55:
		lines.append("[ ok ] memoryd    back")
	if t >= 0.65:
		lines.append("[ ok ] netd        back")
	if t >= 0.75:
		lines.append("[ ok ] storaged    back")
	if t >= 0.85:
		lines.append("> hello again.")
	for i in lines.size():
		c.put(x + 2, y + 2 + i, lines[i])


## The map of the machine: three regions wired to the Core. `corruption` (0..1) eats it from
## the Core outward; `virus` puts the virus in the Core.
static func _system(c: Canvas, t: float, corruption: float, virus: bool) -> void:
	var status := ["online", "online", "online", "integrity 100%"]
	if corruption > 0.15:
		status = ["LEAKING", "PACKET LOSS", "DISK FULL", "integrity %d%%" % int(100.0 - corruption * 77.0)]
	c.box(2, 1, 18, 5)
	c.put(4, 2, "MEMORY")
	c.put(4, 3, status[0])
	c.box(52, 1, 18, 5)
	c.put(54, 2, "NETWORK")
	c.put(54, 3, status[1])
	c.box(2, 16, 18, 5)
	c.put(4, 17, "STORAGE")
	c.put(4, 18, status[2])
	c.box(27, 8, 18, 6)
	c.put(29, 9, "CORE")
	c.put(29, 10, status[3])
	var paths := _wires()
	for path in paths:
		for p: Vector2i in path:
			var up := _linked(path, p, Vector2i(0, 1))
			var side := _linked(path, p, Vector2i(1, 0))
			c.put(p.x, p.y, "+" if up and side else ("|" if up else "-"))
	if corruption < 0.5:  # data still flows
		for path in paths:
			for k in 3:
				var i := int(fposmod(t * 2.5 + k / 3.0, 1.0) * path.size())
				var p: Vector2i = path[i]
				c.put(p.x, p.y, "*")
	if corruption > 0.0:
		var centre := Vector2(36, 11)
		var tick := int(t * 20.0)
		for yy in HEIGHT:
			for xx in WIDTH:
				if c.at(xx, yy) == " ":
					continue
				var d := Vector2(xx, yy).distance_to(centre) / 40.0
				if d < corruption * 1.1 and _hash(xx, yy, tick) < 0.85:
					c.put(xx, yy, _noise(xx * 31 + yy, tick))
	if virus:
		c.put(33, 11, "(@_@)")


static func _wires() -> Array:
	var memory: Array[Vector2i] = []
	for x in range(20, 33):
		memory.append(Vector2i(x, 3))
	for y in range(4, 8):
		memory.append(Vector2i(32, y))
	var network: Array[Vector2i] = []
	for x in range(51, 39, -1):
		network.append(Vector2i(x, 3))
	for y in range(4, 8):
		network.append(Vector2i(40, y))
	var storage: Array[Vector2i] = []
	for x in range(20, 35):
		storage.append(Vector2i(x, 18))
	for y in range(17, 13, -1):
		storage.append(Vector2i(34, y))
	return [memory, network, storage]


## True when the path has a step next to `p` along `axis` (either way).
static func _linked(path: Array, p: Vector2i, axis: Vector2i) -> bool:
	return path.has(p + axis) or path.has(p - axis)


static func _small_computer(c: Canvas, x: int, y: int, noise: float, tick: int) -> void:
	c.box(x, y, 18, 7)
	c.put(x + 5, y + 7, "_|____|_")
	for r in 5:
		for col in 16:
			if _hash(col, r, tick) < noise:
				c.put(x + 1 + col, y + 1 + r, _noise(col + r * 16, tick))
	if noise <= 0.0:
		c.put(x + 2, y + 2, "> _")


static func _mail(c: Canvas, t: float) -> void:
	_small_computer(c, 50, 7, 0.0, 0)
	var move := clampf(t / 0.75, 0.0, 1.0)
	var x := int(lerpf(2.0, 37.0, 1.0 - pow(1.0 - move, 2.0)))
	var y := 9 + int(sin(t * TAU * 2.0) * 1.2) if move < 1.0 else 9
	c.lines(x, y, ENVELOPE)
	if t > 0.25:
		var lx := mini(x - 1, 49 - 25)
		c.put(lx, y - 3, "From:    ???")
		c.put(lx, y - 2, "Subject: URGENT open me")
	if move >= 1.0:
		c.put(x + 12, y + 2, "-->")


static func _open(c: Canvas, t: float) -> void:
	var tick := int(t * 16.0)
	_small_computer(c, 50, 7, maxf((t - 0.55) * 2.0, 0.0), tick)
	if t < 0.2:
		c.lines(37, 9, ENVELOPE)
		c.put(30, 16, "> open")
		return
	c.lines(37, 7, ENVELOPE_OPEN)
	var rise := int(clampf((t - 0.2) / 0.5, 0.0, 1.0) * 6.0)
	c.lines(36, 6 - rise, VIRUS)
	c.put(30, 16, "> open")
	if t > 0.7:
		c.put(30, 18, "virusd: hello.")


static func _leak(c: Canvas, t: float) -> void:
	c.box(22, 2, 28, 10)
	c.put(24, 3, "MEMORY")
	for r in 6:
		for col in 24:
			var bit := "1" if _hash(col, r, 3) > 0.5 else "0"
			var h := _hash(col, r, 9)
			var drop := 0
			if h < t:
				drop = int((t - h) * 40.0)
			var yy := 5 + r + drop
			if drop > 0 and yy < 12:
				yy = 12 + drop / 2
			if yy < HEIGHT - 2:
				c.put(24 + col, yy, bit if drop == 0 else ".")
	c.put(24, HEIGHT - 1, "MEMORY ... leaking %d%%" % int(t * 100.0))


static func _cut(c: Canvas, t: float) -> void:
	c.box(4, 7, 14, 5)
	c.put(6, 9, "NODE A")
	c.box(54, 7, 14, 5)
	c.put(56, 9, "NODE B")
	var broken := t > 0.35
	for x in range(18, 54):
		if broken and x >= 34 and x <= 37:
			continue
		c.put(x, 9, "-")
	if broken:
		c.put(34, 8, "*")
		c.put(37, 10, "*")
	for k in 4:
		var u := fposmod(t * 1.8 + k / 4.0, 1.0)
		var x := int(lerpf(18.0, 53.0, u))
		if broken and x >= 33:
			var fall := int((x - 33) * 0.6)
			if 9 + fall < HEIGHT - 2:
				c.put(33, 9 + fall, "o")
		else:
			c.put(x, 9, "o")
	c.put(22, 18, "NETWORK ... packet loss %d%%" % int(clampf((t - 0.35) * 160.0, 0.0, 100.0)))


static func _full(c: Canvas, t: float) -> void:
	c.box(14, 2, 44, 14)
	c.put(16, 3, "STORAGE  /dev/disk0")
	var share := clampf(t * 1.25, 0.0, 1.0)
	var filled := int(share * 36.0)
	c.put(16, 5, "[" + "#".repeat(filled) + ".".repeat(36 - filled) + "]")
	c.put(16, 6, "%3d%% used" % int(share * 100.0))
	var start := int(t * 30.0)
	for r in 7:
		c.put(16, 8 + r, "virusd_copy_%04d.bin   written" % (start + r))
	if share >= 1.0 and int(t * 10.0) % 2 == 0:
		c.put(28, 17, "!! DISK FULL !!")


static func _dark(c: Canvas, t: float) -> void:
	if int(t * 6.0) % 2 == 0:
		c.put(26, 8, "core integrity  23%")
	var beat := "__/\\____" if t < 0.6 else "________"
	var shift := int(t * 24.0)
	var line := ""
	for i in 60:
		line += beat[(i + shift) % beat.length()]
	c.put(6, 12, line)
	if t > 0.7:
		c.put(25, 15, "the system is going down")


static func _birth(c: Canvas, t: float) -> void:
	var x0 := 22
	var y0 := 6
	var tick := int(t * 14.0)
	for r in REPAIR.size():
		var row := REPAIR[r]
		for col in row.length():
			if row[col] == " ":
				continue
			var h := _hash(col, r, 21)
			if h < t * 1.2 - 0.1:
				c.put(x0 + col, y0 + r, row[col])
			elif h < t * 1.2 + 0.3:
				c.put(x0 + col, y0 + r, _noise(col + r * 40, tick))
	if t > 0.85:
		c.put(26, 16, "repair.exe compiled")


static func _title(c: Canvas, t: float, title: String, sub: String) -> void:
	var w := title.length() + 8
	var x := (WIDTH - w) / 2
	c.box(x, 7, w, 5)
	var shown := int(clampf(t / 0.6, 0.0, 1.0) * title.length())
	c.put(x + 4, 9, title.substr(0, shown))
	if t > 0.65:
		c.put((WIDTH - sub.length() - 2) / 2, 14, "> " + sub)


static func _shatter(c: Canvas, t: float) -> void:
	var x0 := 29
	var y0 := 7
	var burst := clampf((t - 0.2) / 0.8, 0.0, 1.0)  # whole for a moment, then it breaks
	for r in VIRUS.size():
		var row := VIRUS[r]
		for col in row.length():
			if row[col] == " ":
				continue
			var dir := Vector2(col - 6.0, r - 2.0).normalized()
			var speed := 6.0 + _hash(col, r, 5) * 14.0
			var p := Vector2(x0 + col, y0 + r) + dir * speed * burst \
					+ Vector2(0, 18.0 * burst * burst)
			var ch := row[col] if burst < 0.15 else _noise(col + r * 13, 1)
			c.put(int(p.x), int(p.y), ch)
	if t > 0.6:
		c.put(27, 19, "virusd: terminated")


static func _learned(c: Canvas, t: float, extra: PackedStringArray) -> void:
	c.box(6, 1, 60, 20)
	c.put(9, 2, "repair.exe learned:")
	var lines := extra if not extra.is_empty() else PackedStringArray(["(nothing logged this run)"])
	var shown := int(clampf(t / 0.8, 0.0, 1.0) * lines.size() + 0.999)
	for i in mini(shown, 16):
		c.put(9, 4 + i, ("- " + lines[i]).substr(0, 54))
	if int(t * 8.0) % 2 == 0:
		c.put(9, 5 + mini(shown, 16), "_")


static func _continued(c: Canvas, t: float) -> void:
	_title(c, t, "T O   B E   C O N T I N U E D . . .", "system restored")
	if t > 0.75 and int(t * 8.0) % 2 == 0:
		c.put(52, 20, "virusd.bak found")


static func _hash(x: int, y: int, s: int) -> float:
	return fposmod(sin(x * 12.9898 + y * 78.233 + s * 37.719) * 43758.5453, 1.0)


static func _noise(i: int, tick: int) -> String:
	return NOISE[int(_hash(i, tick, 11) * NOISE.length()) % NOISE.length()]


## A WIDTH x HEIGHT grid of characters; writes off the edge are dropped.
class Canvas:
	var cells: PackedStringArray

	func _init() -> void:
		cells.resize(WIDTH * HEIGHT)
		cells.fill(" ")

	func at(x: int, y: int) -> String:
		if x < 0 or y < 0 or x >= WIDTH or y >= HEIGHT:
			return " "
		return cells[y * WIDTH + x]

	func put(x: int, y: int, text: String) -> void:
		if y < 0 or y >= HEIGHT:
			return
		for i in text.length():
			var xx := x + i
			if xx >= 0 and xx < WIDTH:
				cells[y * WIDTH + xx] = text[i]

	func lines(x: int, y: int, rows: Array[String]) -> void:
		for r in rows.size():
			var row := rows[r]
			for i in row.length():
				if row[i] != " ":
					put(x + i, y + r, row[i])

	func box(x: int, y: int, w: int, h: int) -> void:
		put(x, y, "+" + "-".repeat(w - 2) + "+")
		put(x, y + h - 1, "+" + "-".repeat(w - 2) + "+")
		for r in range(1, h - 1):
			put(x, y + r, "|")
			put(x + w - 1, y + r, "|")

	func text() -> String:
		var rows: PackedStringArray = []
		for y in HEIGHT:
			rows.append("".join(cells.slice(y * WIDTH, (y + 1) * WIDTH)).rstrip(" "))
		return "\n".join(rows)
