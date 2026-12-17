extends RefCounted
## Tiny offline synth for tools/make_music.gd (10.2). Every voice returns one note as
## samples (PackedFloat32Array, mono, -1..1); add() mixes it into a loop buffer and wraps
## what runs past the end back to the start, so a loop has no click at its seam.
## Only oscillators, noise, envelopes and one filter: no samples from anyone else.

var rate: int
var _rng := RandomNumberGenerator.new()


func _init(sample_rate: int, noise_seed: int = 4213) -> void:
	rate = sample_rate
	_rng.seed = noise_seed


## Mixes `note` into `buf` at sample `start`, wrapping past the end, times `gain`.
static func add(buf: PackedFloat32Array, start: int, note: PackedFloat32Array, gain: float) -> void:
	var n := buf.size()
	for i in note.size():
		var j := (start + i) % n
		buf[j] += note[i] * gain


## Scales the buffer so its loudest sample is `peak`.
static func normalize(buf: PackedFloat32Array, peak: float) -> void:
	var top := 0.0
	for s in buf:
		top = maxf(top, absf(s))
	if top <= 0.0:
		return
	var k := peak / top
	for i in buf.size():
		buf[i] *= k


## MIDI note number -> Hz (69 = A4 = 440).
static func hz(midi: float) -> float:
	return 440.0 * pow(2.0, (midi - 69.0) / 12.0)


## Four-on-the-floor kick: a sine whose pitch drops fast, plus a short click.
func kick(length: float = 0.4, top_hz: float = 160.0, low_hz: float = 44.0) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(length * rate))
	var phase := 0.0
	for i in out.size():
		var t := float(i) / rate
		var f := low_hz + (top_hz - low_hz) * exp(-t * 38.0)
		phase += TAU * f / rate
		var body := sin(phase) * exp(-t * 7.0)
		var click := _rng.randf_range(-1.0, 1.0) * exp(-t * 400.0) * 0.4
		out[i] = tanh((body + click) * 1.6)
	return out


## Hi-hat: white noise through a high-pass, short (closed) or long (open) tail.
func hat(open: bool = false) -> PackedFloat32Array:
	var length := 0.3 if open else 0.06
	var out := PackedFloat32Array()
	out.resize(int(length * rate))
	var last_in := 0.0
	var last_out := 0.0
	for i in out.size():
		var t := float(i) / rate
		var x := _rng.randf_range(-1.0, 1.0)
		last_out = 0.86 * (last_out + x - last_in)  # one-pole high-pass
		last_in = x
		out[i] = last_out * exp(-t * (9.0 if open else 70.0))
	return out


## Clap: three quick noise bursts and a short band-passed tail.
func clap() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(0.25 * rate))
	var low := 0.0
	var band := 0.0
	var f := 2.0 * sin(PI * 1400.0 / rate)
	for i in out.size():
		var t := float(i) / rate
		var bursts := exp(-fmod(t, 0.011) * 300.0) if t < 0.033 else 0.0
		var env := maxf(bursts, exp(-t * 18.0) * 0.7)
		var x := _rng.randf_range(-1.0, 1.0)
		low += f * band
		var high := x - low - 0.5 * band
		band += f * high
		out[i] = band * env * 1.5
	return out


## Acid-style bass: a saw through a resonant low-pass whose cutoff falls from
## `cut_start` to `cut_end` Hz over the note.
func acid(freq: float, length: float, cut_start: float, cut_end: float, resonance: float = 0.25) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(length * rate))
	var phase := 0.0
	var low := 0.0
	var band := 0.0
	for i in out.size():
		var t := float(i) / rate
		phase = fmod(phase + freq / rate, 1.0)
		var saw := phase * 2.0 - 1.0
		var cut := minf(cut_end + (cut_start - cut_end) * exp(-t * 14.0), rate / 7.0)
		var f := 2.0 * sin(PI * cut / rate)
		low += f * band
		var high := saw - low - resonance * band
		band += f * high
		var env := minf(t * 400.0, 1.0) * exp(-t * 3.0)
		out[i] = tanh(low * 1.8) * env
	return out


## Pad: each note is three slightly detuned saws, darkened by a low-pass, with a slow
## swell in and out. `freqs` is the chord.
func pad(freqs: Array, length: float, cutoff: float = 900.0) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(length * rate))
	var detune := [0.996, 1.0, 1.005]
	var phases := []
	for k in freqs.size() * 3:
		phases.append(_rng.randf())
	var low := 0.0
	var a := 1.0 - exp(-TAU * cutoff / rate)  # one-pole low-pass
	for i in out.size():
		var t := float(i) / rate
		var s := 0.0
		for k in phases.size():
			var f: float = freqs[k / 3] * detune[k % 3]
			phases[k] = fmod(phases[k] + f / rate, 1.0)
			s += phases[k] * 2.0 - 1.0
		low += a * (s / phases.size() - low)
		var env := minf(t / 0.6, 1.0) * minf((length - t) / 0.8, 1.0)
		out[i] = low * maxf(env, 0.0)
	return out


## Lead pluck: a narrow pulse wave that decays quickly (the arp).
func pluck(freq: float, length: float, width: float = 0.3) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(length * rate))
	var phase := 0.0
	var low := 0.0
	for i in out.size():
		var t := float(i) / rate
		phase = fmod(phase + freq / rate, 1.0)
		var pulse := 1.0 if phase < width else -1.0
		var a := 1.0 - exp(-TAU * (300.0 + 4000.0 * exp(-t * 20.0)) / rate)
		low += a * (pulse - low)
		out[i] = low * exp(-t * 9.0)
	return out


## Siren drone for danger: two detuned sines a tritone apart, wobbling in pitch.
func siren(freq: float, length: float, wobble_hz: float = 0.5) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(length * rate))
	var p1 := 0.0
	var p2 := 0.0
	for i in out.size():
		var t := float(i) / rate
		var bend := 1.0 + 0.03 * sin(TAU * wobble_hz * t)
		p1 += TAU * freq * bend / rate
		p2 += TAU * freq * 1.414 * (2.0 - bend) / rate
		var env := minf(t / 0.3, 1.0) * minf((length - t) / 0.3, 1.0)
		out[i] = (sin(p1) + 0.6 * sin(p2) + 0.3 * sin(p1 * 3.0)) * 0.5 * maxf(env, 0.0)
	return out


## Noise sweep: band-passed noise whose centre glides from `from_hz` to `to_hz`
## (rising = riser, falling = the tail of an impact).
func sweep(length: float, from_hz: float, to_hz: float, fade_in: bool) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(length * rate))
	var low := 0.0
	var band := 0.0
	for i in out.size():
		var t := float(i) / rate
		var k := t / length
		var centre := minf(from_hz * pow(to_hz / from_hz, k), rate / 7.0)
		var f := 2.0 * sin(PI * centre / rate)
		var x := _rng.randf_range(-1.0, 1.0)
		low += f * band
		var high := x - low - 0.3 * band
		band += f * high
		var env := k if fade_in else exp(-t * 3.0)
		out[i] = band * env * 0.6
	return out


## Glass bell for the puzzle loop: a sine with two inharmonic partials, long soft decay.
func bell(freq: float, length: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(length * rate))
	for i in out.size():
		var t := float(i) / rate
		var s := sin(TAU * freq * t) + 0.4 * sin(TAU * freq * 2.76 * t) * exp(-t * 4.0) \
				+ 0.2 * sin(TAU * freq * 5.4 * t) * exp(-t * 9.0)
		out[i] = s * minf(t * 200.0, 1.0) * exp(-t * 2.2) * 0.5
	return out


## Writes mono 16-bit WAV, then ffmpeg's built-in Vorbis encoder makes the OGG.
## Returns ffmpeg's exit code.
static func write_ogg(buf: PackedFloat32Array, sample_rate: int, wav_path: String, ogg_path: String,
		ffmpeg: String, quality: float, channels: int = 2) -> int:
	var bytes := PackedByteArray()
	bytes.resize(buf.size() * 2)
	for i in buf.size():
		bytes.encode_s16(i * 2, int(clampf(buf[i], -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sample_rate
	wav.stereo = false
	wav.data = bytes
	wav.save_to_wav(wav_path)
	return OS.execute(ffmpeg, ["-y", "-loglevel", "error", "-i", wav_path, "-c:a", "vorbis", "-strict", "-2",
			"-ac", str(channels), "-q:a", str(quality), ogg_path])
