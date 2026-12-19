extends RefCounted
## Sound effect voices for tools/make_sfx.gd (4.10, 5.9, 10.3): whooshes, impacts,
## booms, creature calls and region drones, made from oscillators, noise, envelopes
## and simple filters. Every call takes a `seed`, so variants of one sound differ.
## Mono, -1..1; make_sfx.gd normalizes and encodes them.

var rate: int
var _rng := RandomNumberGenerator.new()


func _init(sample_rate: int) -> void:
	rate = sample_rate


func _buf(seconds: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(seconds * rate))
	return out


## Band-passed noise whose centre moves from `from_hz` to `to_hz`, under `env(k)` (k 0..1).
func _noise_band(out: PackedFloat32Array, from_hz: float, to_hz: float, q: float, env: Callable, gain: float) -> void:
	var low := 0.0
	var band := 0.0
	for i in out.size():
		var k := float(i) / out.size()
		var centre := minf(from_hz * pow(to_hz / from_hz, k), rate / 7.0)
		var f := 2.0 * sin(PI * centre / rate)
		low += f * band
		var high := _rng.randf_range(-1.0, 1.0) - low - q * band
		band += f * high
		out[i] += band * env.call(k) * gain


## Pitch-dropping sine thump (body of hits, steps, booms).
func _thump(out: PackedFloat32Array, top_hz: float, low_hz: float, drop: float, decay: float, gain: float) -> void:
	var phase := 0.0
	for i in out.size():
		var t := float(i) / rate
		phase += TAU * (low_hz + (top_hz - low_hz) * exp(-t * drop)) / rate
		out[i] += sin(phase) * exp(-t * decay) * gain


## Keeps every `hold`th sample and repeats it: the crunchy "data" grit.
static func _crush(out: PackedFloat32Array, hold: int) -> void:
	var keep := 0.0
	for i in out.size():
		if i % hold == 0:
			keep = out[i]
		out[i] = keep


## Air swing: a noise sweep up and back down; heavy = longer and lower.
func whoosh(seed: int, heavy: bool) -> PackedFloat32Array:
	_rng.seed = seed
	var out := _buf(0.4 if heavy else 0.22)
	var top := _rng.randf_range(2500.0, 3500.0) * (0.6 if heavy else 1.0)
	_noise_band(out, top * 0.25, top, 0.6, func(k: float) -> float: return sin(PI * k) * sin(PI * k), 1.0)
	return out


## Cable lash: a thin whip crack at the end of a fast rising whistle.
func lash(seed: int) -> PackedFloat32Array:
	_rng.seed = seed
	var out := whoosh(seed, false)
	var crack := int(out.size() * 0.75)
	for i in range(crack, out.size()):
		out[i] += _rng.randf_range(-1.0, 1.0) * exp(-float(i - crack) / rate * 90.0) * 1.2
	return out


## Meaty data hit: a low thump, a crunchy noise burst and a short glitch blip.
func impact(seed: int) -> PackedFloat32Array:
	_rng.seed = seed
	var out := _buf(0.3)
	_thump(out, _rng.randf_range(180.0, 240.0), 55.0, 30.0, 14.0, 0.9)
	_noise_band(out, 3000.0, 600.0, 0.4, func(k: float) -> float: return exp(-k * 9.0), 1.4)
	_crush(out, _rng.randi_range(3, 6))
	return out


## Kill splat: wet low noise sliding down with a squelch.
func splat(seed: int) -> PackedFloat32Array:
	_rng.seed = seed
	var out := _buf(0.5)
	_noise_band(out, 1800.0, 120.0, 0.25, func(k: float) -> float: return minf(k * 40.0, 1.0) * exp(-k * 5.0), 1.6)
	_thump(out, 120.0, 40.0, 12.0, 8.0, 0.7)
	return out


## Explosion: a huge falling thump and a long rumbling noise tail.
func boom(seed: int) -> PackedFloat32Array:
	_rng.seed = seed
	var out := _buf(1.4)
	_thump(out, 140.0, 28.0, 6.0, 3.5, 1.0)
	_noise_band(out, 2500.0, 60.0, 0.2, func(k: float) -> float: return exp(-k * 4.0), 1.8)
	_crush(out, 2)
	return out


## Player hurt: a dull hit under a burst of random square glitches.
func glitch_hit(seed: int) -> PackedFloat32Array:
	_rng.seed = seed
	var out := _buf(0.35)
	_thump(out, 160.0, 50.0, 25.0, 12.0, 0.8)
	var phase := 0.0
	var freq := 400.0
	for i in out.size():
		if i % int(rate * 0.025) == 0:
			freq = _rng.randf_range(200.0, 1600.0)
		phase = fmod(phase + freq / rate, 1.0)
		out[i] += (1.0 if phase < 0.5 else -1.0) * 0.35 * exp(-float(i) / rate * 8.0)
	_crush(out, 4)
	return out


## Takedown slash: a sharp high sweep with a metallic ring.
func slash(seed: int) -> PackedFloat32Array:
	_rng.seed = seed
	var out := _buf(0.45)
	_noise_band(out, 1500.0, 7000.0, 0.5, func(k: float) -> float: return exp(-k * 6.0), 1.2)
	var ring := _rng.randf_range(1800.0, 2600.0)
	for i in out.size():
		var t := float(i) / rate
		out[i] += (sin(TAU * ring * t) + 0.5 * sin(TAU * ring * 1.47 * t)) * exp(-t * 10.0) * 0.25
	return out


## Soft footstep: a tiny thump and a scuff of noise.
func step(seed: int) -> PackedFloat32Array:
	_rng.seed = seed
	var out := _buf(0.12)
	_thump(out, _rng.randf_range(110.0, 150.0), 60.0, 40.0, 40.0, 0.8)
	_noise_band(out, 1500.0, 800.0, 0.8, func(k: float) -> float: return exp(-k * 12.0), 0.6)
	return out


## Insect chitter loop: fast clicks in bursts, band-passed high. `seconds` long, loops.
func chitter(seed: int, seconds: float, base_hz: float) -> PackedFloat32Array:
	_rng.seed = seed
	var out := _buf(seconds)
	var t := 0.0
	while t < seconds - 0.05:
		var clicks := _rng.randi_range(3, 7)
		for c in clicks:
			var start := int((t + c * 0.018) * rate)
			for j in int(0.006 * rate):
				if start + j < out.size():
					out[start + j] += sin(TAU * base_hz * j / rate) * exp(-float(j) / rate * 900.0)
		t += _rng.randf_range(0.25, 0.7)
	return out


## Creature call: a buzzy saw gliding from `from_hz` to `to_hz` with vibrato (screech,
## squeal, hiss when `noise` is high).
func call_voice(seed: int, seconds: float, from_hz: float, to_hz: float, noise: float) -> PackedFloat32Array:
	_rng.seed = seed
	var out := _buf(seconds)
	var phase := 0.0
	for i in out.size():
		var t := float(i) / rate
		var k := t / seconds
		var f := from_hz * pow(to_hz / from_hz, k) * (1.0 + 0.04 * sin(TAU * 22.0 * t))
		phase = fmod(phase + f / rate, 1.0)
		var env := minf(t * 60.0, 1.0) * (1.0 - k)
		out[i] = ((phase * 2.0 - 1.0) * (1.0 - noise) + _rng.randf_range(-1.0, 1.0) * noise) * env
	_noise_band(out, from_hz, to_hz, 0.3, func(k: float) -> float: return 1.0 - k, noise * 0.8)
	return out


## Bite: two quick clicks and a snap.
func bite(seed: int, pitch: float) -> PackedFloat32Array:
	_rng.seed = seed
	var out := _buf(0.18)
	for at in [0.0, 0.05]:
		var start := int(at * rate)
		for j in int(0.03 * rate):
			out[start + j] += sin(TAU * pitch * j / rate) * exp(-float(j) / rate * 120.0)
	_noise_band(out, 4000.0, 1500.0, 0.5, func(k: float) -> float: return exp(-k * 14.0), 0.8)
	return out


## Death crunch: a cracking noise burst with a falling groan.
func crunch(seed: int, groan_hz: float) -> PackedFloat32Array:
	_rng.seed = seed
	var out := call_voice(seed, 0.7, groan_hz, groan_hz * 0.35, 0.3)
	_noise_band(out, 2500.0, 300.0, 0.2, func(k: float) -> float: return exp(-k * 7.0), 1.5)
	_crush(out, 3)
	return out


## Region drone loop: low hum (two detuned sines), filtered noise wash and rare glitch
## blips. `root_hz` and `air_hz` give each region its colour. Loops seamlessly because
## every sine fits a whole number of cycles in `seconds`.
func drone(seed: int, seconds: float, root_hz: float, air_hz: float, blips: int) -> PackedFloat32Array:
	_rng.seed = seed
	var out := _buf(seconds)
	var cycles := roundf(root_hz * seconds) / seconds
	var beat := roundf(root_hz * 1.006 * seconds) / seconds
	var wobble := roundf(0.25 * seconds) / seconds
	for i in out.size():
		var t := float(i) / rate
		out[i] = (sin(TAU * cycles * t) + 0.7 * sin(TAU * beat * t) + 0.25 * sin(TAU * cycles * 2.0 * t)) \
				* (0.8 + 0.2 * sin(TAU * wobble * t)) * 0.4
	_noise_band(out, air_hz, air_hz, 0.15, func(_k: float) -> float: return 1.0, 0.25)
	for b in blips:
		var start := _rng.randi_range(0, out.size() - int(0.1 * rate))
		var f := _rng.randf_range(600.0, 2400.0)
		for j in int(0.08 * rate):
			out[start + j] += (1.0 if fmod(f * j / rate, 1.0) < 0.5 else -1.0) * 0.15 * (1.0 - float(j) / (0.08 * rate))
	return out


## Skill sounds (x, 18 Dec 2026: skills must feel big). Each one stacks the voices above.

## Cache Dash: a heavy rush of air with a bit-crushed zip on top (data moving fast).
func skill_dash(seed: int) -> PackedFloat32Array:
	_rng.seed = seed
	var out := _buf(0.5)
	_noise_band(out, 600.0, 4200.0, 0.5, func(k: float) -> float: return sin(PI * k) * exp(-k * 1.5), 1.3)
	var phase := 0.0
	for i in out.size():
		var t := float(i) / rate
		phase = fmod(phase + lerpf(300.0, 2400.0, minf(t / 0.3, 1.0)) / rate, 1.0)
		out[i] += (1.0 if phase < 0.5 else -1.0) * 0.18 * exp(-t * 6.0)
	_crush(out, 4)
	return out


## Ping: a sonar blip, a clean high sine with two fading echoes.
func skill_ping(seed: int) -> PackedFloat32Array:
	_rng.seed = seed
	var out := _buf(1.0)
	var f := _rng.randf_range(1500.0, 1700.0)
	for echo in 3:
		var start := echo * 0.22
		var gain := pow(0.45, echo)
		for i in range(int(start * rate), out.size()):
			var t := float(i) / rate - start
			out[i] += sin(TAU * f * t) * exp(-t * 14.0) * gain * minf(t * 400.0, 1.0)
	return out


## Defrag Sweep: a long heavy whoosh that ends in a deep thump and crackle.
func skill_sweep(seed: int) -> PackedFloat32Array:
	_rng.seed = seed
	var out := whoosh(seed, true)
	out.resize(int(0.7 * rate))
	var hit := _buf(0.7)
	_thump(hit, 170.0, 40.0, 14.0, 7.0, 1.0)
	_noise_band(hit, 2600.0, 400.0, 0.3, func(k: float) -> float: return exp(-k * 8.0), 1.0)
	for i in out.size():
		out[i] += hit[i]
	_crush(out, 3)
	return out


## Firewall: a rising electric hum that crackles as the shell closes.
func skill_wall(seed: int) -> PackedFloat32Array:
	_rng.seed = seed
	var out := _buf(0.8)
	for i in out.size():
		var t := float(i) / rate
		var f := lerpf(90.0, 220.0, minf(t / 0.25, 1.0))
		out[i] = (sin(TAU * f * t) + 0.5 * sin(TAU * f * 2.01 * t)) * 0.5 * minf(t * 30.0, 1.0) * exp(-t * 2.5)
	_noise_band(out, 5000.0, 1500.0, 0.3, func(k: float) -> float: return 0.6 * exp(-k * 3.0), 0.8)
	_crush(out, 5)
	return out


## Kill -9: a hard metallic slash over a sub drop and a burst of glitch.
func skill_kill(seed: int) -> PackedFloat32Array:
	_rng.seed = seed
	var out := slash(seed)
	out.resize(int(0.9 * rate))
	var low := _buf(0.9)
	_thump(low, 120.0, 30.0, 5.0, 4.0, 1.2)
	var glitch := glitch_hit(seed + 1)
	for i in out.size():
		out[i] += low[i] + (glitch[i] * 0.6 if i < glitch.size() else 0.0)
	return out
