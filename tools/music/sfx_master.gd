extends RefCounted
## The last pass over a generated sound (x 19 Dec 2026, "sounds are bad"): pitch it down, roll
## off the highs, give impacts a low body, warm it with soft saturation and put it in a small
## dark room, so the effects sit in the game's heavy, broken-machine mood instead of
## sounding thin and shrill. Used by tools/make_sfx.gd and tools/make_ui_sfx.gd.
##
## A profile is a Dictionary: pitch (x, < 1 lower), lowpass (Hz, 0 off), body ([Hz, amount]),
## drive (tanh gain, 0 off), room ([mix, size 0..1]).


## Runs every step a profile names, in a fixed order.
static func process(buf: PackedFloat32Array, rate: int, profile: Dictionary) -> PackedFloat32Array:
	var out := buf
	if profile.has("pitch"):
		out = pitch(out, float(profile.pitch))
	if profile.has("body"):
		out = body(out, rate, float(profile.body[0]), float(profile.body[1]))
	if float(profile.get("lowpass", 0.0)) > 0.0:
		out = lowpass(out, rate, float(profile.lowpass))
	if float(profile.get("drive", 0.0)) > 0.0:
		out = saturate(out, float(profile.drive))
	if profile.has("room"):
		out = room(out, rate, float(profile.room[0]), float(profile.room[1]))
	return out


## Plays the sound `factor` times as fast (linear resampling): 0.8 is lower and 25 % longer.
static func pitch(buf: PackedFloat32Array, factor: float) -> PackedFloat32Array:
	var n := int(buf.size() / factor)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var at := i * factor
		var j := int(at)
		var k := at - j
		var a := buf[j] if j < buf.size() else 0.0
		var b := buf[j + 1] if j + 1 < buf.size() else 0.0
		out[i] = a + (b - a) * k
	return out


## Two one-pole low-passes in a row (12 dB per octave above `cutoff`).
static func lowpass(buf: PackedFloat32Array, rate: int, cutoff: float) -> PackedFloat32Array:
	var a := 1.0 - exp(-TAU * cutoff / rate)
	var out := buf.duplicate()
	for _pass in 2:
		var y := 0.0
		for i in out.size():
			y += a * (out[i] - y)
			out[i] = y
	return out


## Adds a low sine that follows the sound's loudness: the thud under a hit.
static func body(buf: PackedFloat32Array, rate: int, hz: float, amount: float) -> PackedFloat32Array:
	var out := buf.duplicate()
	var env := 0.0
	var release := exp(-1.0 / (0.06 * rate))
	for i in out.size():
		env = maxf(absf(buf[i]), env * release)
		out[i] += sin(TAU * hz * i / rate * (1.0 - 0.3 * float(i) / out.size())) * env * amount
	return out


static func saturate(buf: PackedFloat32Array, drive: float) -> PackedFloat32Array:
	var out := buf.duplicate()
	var norm := tanh(drive)
	for i in out.size():
		out[i] = tanh(out[i] * drive) / norm
	return out


## A small Schroeder room (4 combs, 2 all-passes), dark and short; the tail adds about
## 0.2-0.5 s. mix is the wet share, size 0..1 the decay.
static func room(buf: PackedFloat32Array, rate: int, mix: float, size: float) -> PackedFloat32Array:
	var tail := int((0.2 + 0.3 * size) * rate)
	var dry := buf.duplicate()
	dry.resize(buf.size() + tail)
	var wet := PackedFloat32Array()
	wet.resize(dry.size())
	var feedback := 0.6 + 0.25 * size
	for ms in [29.7, 37.1, 41.1, 43.7]:
		var d := int(ms / 1000.0 * rate)
		var line := PackedFloat32Array()
		line.resize(d)
		var damp := 0.0
		for i in dry.size():
			var y := line[i % d]
			damp += 0.4 * (y - damp)  # a dark room: the echoes lose their highs
			line[i % d] = dry[i] + damp * feedback
			wet[i] += y * 0.25
	for ms in [5.0, 1.7]:
		var d := int(ms / 1000.0 * rate)
		var line := PackedFloat32Array()
		line.resize(d)
		for i in wet.size():
			var y := line[i % d]
			var x := wet[i] + y * 0.5
			line[i % d] = x
			wet[i] = y - x * 0.5
	var out := PackedFloat32Array()
	out.resize(dry.size())
	for i in out.size():
		out[i] = dry[i] * (1.0 - mix) + wet[i] * mix
	return out


## How bright a sound is: the energy of its slope against its own energy (a high sound
## changes faster). Used to report before and after; lower is darker.
static func brightness(buf: PackedFloat32Array) -> float:
	var e := 0.0
	var d := 0.0
	for i in range(1, buf.size()):
		e += buf[i] * buf[i]
		d += (buf[i] - buf[i - 1]) * (buf[i] - buf[i - 1])
	return sqrt(d / maxf(e, 1e-9))
