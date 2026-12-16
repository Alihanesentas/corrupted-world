extends SceneTree
## Writes the game's techno music (10.2) with our own synth (tools/music/synth.gd): six
## stems of the same 8-bar loop at 128 BPM in A minor (pad, perc, kick, bass, lead,
## danger), a menu loop and a one-shot "drop" sting. Stems are WAV first, then ffmpeg's
## built-in Vorbis encoder (no libvorbis needed) turns them into OGG in audio/music/. The Music autoload plays the stems together
## and fades them by what happens in the game. Run from the repo root (takes ~1 min):
##   "$GODOT" --headless --path . --script tools/make_music.gd -- [wav_dir] [ffmpeg]

const Synth := preload("res://tools/music/synth.gd")
const RATE := 44100
const BPM := 128.0
const BARS := 8
const OUT_DIR := "res://audio/music/"
## Two bars per chord: Am, F, Dm, Bb (the flat second gives the dark, Phrygian pull).
const CHORDS := [[57, 60, 64], [53, 57, 60], [50, 53, 57], [58, 62, 65]]
## Bass roots (MIDI) for the same chords, low octave.
const ROOTS := [33, 29, 26, 34]
## Loudest sample of each stem; the mix balance is baked in here.
const PEAKS := {
	"pad": 0.65, "perc": 0.8, "kick": 0.95, "bass": 0.5, "lead": 0.45,
	"danger": 0.5, "menu": 0.7, "sting": 0.95,
}

var synth := Synth.new(RATE)
var step_len: float = 60.0 / BPM / 4.0  # one 16th note, seconds
var loop_samples: int = int(round(BARS * 16 * step_len * RATE))


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var wav_dir: String = args[0] if args.size() > 0 else OS.get_user_data_dir() + "/music_wav"
	var ffmpeg: String = args[1] if args.size() > 1 else "ffmpeg"
	DirAccess.make_dir_recursive_absolute(wav_dir)
	var stems := {
		"pad": _pad(), "perc": _perc(), "kick": _kick(), "bass": _bass(),
		"lead": _lead(), "danger": _danger(), "menu": _menu(), "sting": _sting(),
	}
	for stem: String in stems:
		var buf: PackedFloat32Array = stems[stem]
		Synth.normalize(buf, PEAKS[stem])
		var wav := wav_dir.path_join("music_%s.wav" % stem)
		_save_wav(buf, wav)
		var ogg := ProjectSettings.globalize_path(OUT_DIR + "music_%s.ogg" % stem)
		var code := OS.execute(ffmpeg, ["-y", "-loglevel", "error", "-i", wav, "-c:a", "vorbis", "-strict", "-2", "-ac", "2", "-q:a", "5", ogg])
		print("%s: %.1f s -> %s (ffmpeg %d)" % [stem, buf.size() / float(RATE), ogg, code])
	quit()


func _empty() -> PackedFloat32Array:
	var buf := PackedFloat32Array()
	buf.resize(loop_samples)
	return buf


## Sample index of 16th step `step` (counted from the loop start).
func _at(step: float) -> int:
	return int(step * step_len * RATE)


func _pad() -> PackedFloat32Array:
	var buf := _empty()
	for c in CHORDS.size():
		var freqs := []
		for note: int in CHORDS[c]:
			freqs.append(Synth.hz(note))
		freqs.append(Synth.hz(CHORDS[c][0] - 12))  # root an octave down for weight
		Synth.add(buf, _at(c * 32), synth.pad(freqs, 32 * step_len + 0.8, 800.0), 1.0)
	return buf


## Closed hats on the 16ths with accents, open hats on the off-beats, claps on 2 and 4,
## and a glitchy 32nd roll closing bars 4 and 8.
func _perc() -> PackedFloat32Array:
	var buf := _empty()
	var closed := synth.hat(false)
	var open := synth.hat(true)
	var clap := synth.clap()
	var accents := [0.25, 0.12, 0.6, 0.15]
	for bar in BARS:
		for s in 16:
			var step := bar * 16 + s
			var roll := bar % 4 == 3 and s >= 12
			if roll:
				for half in 2:
					Synth.add(buf, _at(step + half * 0.5), closed, 0.3 + 0.1 * (s - 12))
				continue
			if s % 4 == 2:
				Synth.add(buf, _at(step), open, 0.5)
			else:
				Synth.add(buf, _at(step), closed, accents[s % 4])
			if s == 4 or s == 12:
				Synth.add(buf, _at(step), clap, 0.8)
	return buf


## Four on the floor; the last beat of the loop drops out so the turnaround breathes.
func _kick() -> PackedFloat32Array:
	var buf := _empty()
	var kick := synth.kick()
	for beat in BARS * 4:
		if beat == BARS * 4 - 1:
			continue
		Synth.add(buf, _at(beat * 4), kick, 1.0)
	return buf


## Rolling 16th acid bass that leaves the kick's steps empty; the filter opens and
## closes once over the 8 bars.
func _bass() -> PackedFloat32Array:
	var buf := _empty()
	var shape := [0, 0, 12, 0, 0, 1, 0, 7]  # semitones above the root per off-kick step
	for bar in BARS:
		var root: int = ROOTS[bar / 2]
		var sweep := 0.5 - 0.5 * cos(TAU * bar / BARS)
		for s in 16:
			if s % 4 == 0:
				continue
			var interval: int = shape[(bar * 3 + s) % shape.size()]
			var cut := 350.0 + 2200.0 * sweep + (500.0 if s % 4 == 2 else 0.0)
			var note := synth.acid(Synth.hz(root + interval), step_len * 0.9, cut, 180.0, 0.2)
			Synth.add(buf, _at(bar * 16 + s), note, 1.0)
	return buf


## 16th arp over the chord tones two octaves up, with a dotted-8th echo.
func _lead() -> PackedFloat32Array:
	var buf := _empty()
	var order := [0, 1, 2, 3, 2, 1, 0, 2]
	for bar in BARS:
		var chord: Array = CHORDS[bar / 2]
		for s in 16:
			var pick: int = order[s % order.size()]
			var midi: int = chord[pick % 3] + 12 + (12 if pick == 3 else 0)
			var note := synth.pluck(Synth.hz(midi), step_len * 2.0)
			var start := _at(bar * 16 + s)
			for echo in 3:  # dotted 8th = 3 steps
				Synth.add(buf, start + _at(echo * 3), note, pow(0.35, echo))
	return buf


## Low health: a wobbling tritone siren over heartbeat thumps (two per bar, lub-dub).
func _danger() -> PackedFloat32Array:
	var buf := _empty()
	Synth.add(buf, 0, synth.siren(Synth.hz(45), loop_samples / float(RATE), 0.25), 1.0)
	var thump := synth.kick(0.3, 90.0, 38.0)
	for half in BARS * 2:
		Synth.add(buf, _at(half * 8), thump, 1.0)
		Synth.add(buf, _at(half * 8 + 1.5), thump, 0.6)
	return buf


## Menu: the pad an octave lower and darker, with a lone pluck every beat.
func _menu() -> PackedFloat32Array:
	var buf := _empty()
	for c in CHORDS.size():
		var freqs := []
		for note: int in CHORDS[c]:
			freqs.append(Synth.hz(note - 12))
		Synth.add(buf, _at(c * 32), synth.pad(freqs, 32 * step_len + 0.8, 500.0), 1.0)
	for beat in BARS * 4:
		var chord: Array = CHORDS[beat / 8]
		var note := synth.pluck(Synth.hz(chord[beat % 3] + 24), step_len * 6.0, 0.15)
		Synth.add(buf, _at(beat * 4 + 2), note, 0.35)
	Synth.add(buf, 0, synth.sweep(loop_samples / float(RATE), 300.0, 900.0, false), 0.08)
	return buf


## One-shot "drop" for takedown kills: a huge falling kick, a noise crash sliding down
## and a stuttered pluck (the same slice repeated faster and faster).
func _sting() -> PackedFloat32Array:
	var buf := PackedFloat32Array()
	buf.resize(int(3.0 * RATE))
	Synth.add(buf, 0, synth.kick(1.4, 220.0, 30.0), 1.0)
	Synth.add(buf, 0, synth.sweep(2.5, 7000.0, 150.0, false), 0.9)
	Synth.add(buf, 0, synth.acid(Synth.hz(33), 1.2, 3000.0, 120.0, 0.15), 0.6)
	var slice := synth.pluck(Synth.hz(81), 0.05, 0.5)
	var t := 0.15
	var gap := 0.09
	for i in 10:
		Synth.add(buf, int(t * RATE), slice, 0.5 * (1.0 - i / 10.0))
		t += gap
		gap *= 0.8
	return buf


func _save_wav(buf: PackedFloat32Array, path: String) -> void:
	var bytes := PackedByteArray()
	bytes.resize(buf.size() * 2)
	for i in buf.size():
		bytes.encode_s16(i * 2, int(clampf(buf[i], -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = bytes
	wav.save_to_wav(path)
