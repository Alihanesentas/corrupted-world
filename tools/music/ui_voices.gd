extends RefCounted
## Interface voices for tools/make_ui_sfx.gd (12.18): the terminal and circuit panel sounds of
## the teaching chapters. Short square and sine blips, crushed a little so they sit with the
## ASCII look. Every call takes a `seed`, so variants of one sound differ.
## Mono, -1..1; make_ui_sfx.gd normalizes and encodes them.

var rate: int
var _rng := RandomNumberGenerator.new()


func _init(sample_rate: int) -> void:
	rate = sample_rate


func _buf(seconds: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(seconds * rate))
	return out


## Square wave from `start` (seconds) for `length`, gliding from `from_hz` to `to_hz`,
## with a fast attack and an exponential `decay`.
func _square(out: PackedFloat32Array, start: float, length: float, from_hz: float, to_hz: float,
		decay: float, gain: float) -> void:
	var first := int(start * rate)
	var count := mini(int(length * rate), out.size() - first)
	var phase := 0.0
	for i in count:
		var k := float(i) / count
		var t := float(i) / rate
		phase = fmod(phase + from_hz * pow(to_hz / from_hz, k) / rate, 1.0)
		var env := minf(t * 400.0, 1.0) * exp(-t * decay)
		out[first + i] += (1.0 if phase < 0.5 else -1.0) * env * gain


## Keeps every `hold`th sample and repeats it: the lo-fi "data" grit.
static func _crush(out: PackedFloat32Array, hold: int) -> void:
	var keep := 0.0
	for i in out.size():
		if i % hold == 0:
			keep = out[i]
		out[i] = keep


## Key press while typing: a very short bright tick, pitch varies with the seed.
func key(seed: int) -> PackedFloat32Array:
	_rng.seed = seed
	var out := _buf(0.035)
	var pitch := _rng.randf_range(2400.0, 3400.0)
	_square(out, 0.0, 0.035, pitch, pitch * 0.7, 160.0, 0.5)
	for i in int(0.006 * rate):
		out[i] += _rng.randf_range(-1.0, 1.0) * 0.6 * (1.0 - float(i) / (0.006 * rate))
	return out


## Command accepted / test passed: two rising notes (E5 then B5).
func ok(seed: int) -> PackedFloat32Array:
	_rng.seed = seed
	var out := _buf(0.3)
	_square(out, 0.0, 0.09, 659.3, 659.3, 18.0, 0.6)
	_square(out, 0.09, 0.21, 987.8, 987.8, 12.0, 0.6)
	_crush(out, 3)
	return out


## Wrong command / test failed: two low buzzing pulses.
func error(seed: int) -> PackedFloat32Array:
	_rng.seed = seed
	var out := _buf(0.32)
	for n in 2:
		_square(out, n * 0.16, 0.13, 150.0, 140.0, 6.0, 0.5)
		_square(out, n * 0.16, 0.13, 153.0, 143.0, 6.0, 0.35)
	_crush(out, 4)
	return out


## Terminal or panel opening (`up`) or closing: a quick pitch sweep.
func sweep(seed: int, up: bool) -> PackedFloat32Array:
	_rng.seed = seed
	var out := _buf(0.16)
	var low := 320.0
	var high := 1500.0
	_square(out, 0.0, 0.16, low if up else high, high if up else low, 10.0, 0.45)
	_crush(out, 3)
	return out


## Gate slot or bit plate switching: a dry relay click.
func toggle(seed: int) -> PackedFloat32Array:
	_rng.seed = seed
	var out := _buf(0.07)
	var body := _rng.randf_range(900.0, 1300.0)
	var phase := 0.0
	for i in out.size():
		var t := float(i) / rate
		phase += TAU * body * (1.0 + 2.0 * exp(-t * 300.0)) / rate
		out[i] = sin(phase) * exp(-t * 90.0) * 0.6
	for i in int(0.004 * rate):
		out[i] += _rng.randf_range(-1.0, 1.0) * 0.8
	return out


## Network packet / ping: a clean sine blip and a quieter echo.
func ping(seed: int) -> PackedFloat32Array:
	_rng.seed = seed
	var out := _buf(0.4)
	var freq := 1760.0
	for i in out.size():
		var t := float(i) / rate
		var s := sin(TAU * freq * t) * minf(t * 600.0, 1.0) * exp(-t * 22.0)
		var e := 0.0
		if t >= 0.12:
			var te := t - 0.12
			e = sin(TAU * freq * te) * exp(-te * 22.0) * 0.35
		out[i] = (s + e) * 0.6
	return out


## Corrupted data, hash mismatch, deadlock: random square hops, heavily crushed.
func glitch(seed: int) -> PackedFloat32Array:
	_rng.seed = seed
	var out := _buf(0.3)
	var step := int(rate * 0.02)
	var t0 := 0.0
	while t0 < 0.28:
		var f := _rng.randf_range(180.0, 2200.0)
		_square(out, t0, 0.02, f, f, 4.0, 0.45 * (1.0 - t0 / 0.3))
		t0 += float(step) / rate
	_crush(out, 6)
	return out
