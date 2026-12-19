extends SceneTree
## Writes the game's sound effects (4.10 player, 5.9 enemies, 10.3 region ambience) with our
## own voices (tools/music/sfx_voices.gd): OGG into audio/sfx/ (mono content; ffmpeg's built-in
## Vorbis encoder only writes stereo). A sound with variants
## is name_1, name_2... and the Sfx autoload picks one at random. Loops (chitter, hiss,
## amb_*) have their ends cross-faded so they repeat without a click.
## Run from the repo root (a few seconds), then `--import`:
##   "$GODOT" --headless --path . --script tools/make_sfx.gd -- [wav_dir] [ffmpeg]

const Synth := preload("res://tools/music/synth.gd")
const Voices := preload("res://tools/music/sfx_voices.gd")
const Master := preload("res://tools/music/sfx_master.gd")
const RATE := 44100
const OUT_DIR := "res://audio/sfx/"
## Vorbis quality: one-shots a bit better than the quiet ambience beds.
const SHOT_QUALITY := 3
const BED_QUALITY := 1

var v := Voices.new(RATE)


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var wav_dir: String = args[0] if args.size() > 0 else OS.get_user_data_dir() + "/sfx_wav"
	var ffmpeg: String = args[1] if args.size() > 1 else "ffmpeg"
	DirAccess.make_dir_recursive_absolute(wav_dir)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var sounds := _shots()
	var beds := _beds()
	var before := 0.0
	var after := 0.0
	for name: String in sounds:
		var raw: PackedFloat32Array = sounds[name]
		var done := Master.process(raw, RATE, profile_for(name))
		before += Master.brightness(raw)
		after += Master.brightness(done)
		_write(name, done, 0.9, SHOT_QUALITY, wav_dir, ffmpeg)
	print("brightness, mean over %d one-shots: %.3f -> %.3f" % [sounds.size(),
		before / sounds.size(), after / sounds.size()])
	for name: String in beds:
		_write(name, beds[name], 0.8, BED_QUALITY, wav_dir, ffmpeg)
	quit()


## name -> samples for every one-shot, with numbered variants.
func _shots() -> Dictionary:
	var s := {}
	for i in 3:
		s["swing_light_%d" % (i + 1)] = v.whoosh(10 + i, false)
		s["hit_%d" % (i + 1)] = v.impact(20 + i)
		s["step_%d" % (i + 1)] = v.step(30 + i)
		s["bug_bite_%d" % (i + 1)] = v.bite(40 + i, 900.0 + 150.0 * i)
	for i in 2:
		s["swing_heavy_%d" % (i + 1)] = v.whoosh(50 + i, true)
		s["lash_%d" % (i + 1)] = v.lash(60 + i)
		s["kill_%d" % (i + 1)] = v.splat(70 + i)
		s["boom_%d" % (i + 1)] = v.boom(80 + i)
		s["dodge_%d" % (i + 1)] = v.whoosh(90 + i, false)
		s["hurt_%d" % (i + 1)] = v.glitch_hit(100 + i)
		s["slash_%d" % (i + 1)] = v.slash(110 + i)
		s["bug_hurt_%d" % (i + 1)] = v.call_voice(120 + i, 0.25, 2200.0 - 300.0 * i, 1300.0, 0.2)
		s["worm_bite_%d" % (i + 1)] = v.bite(130 + i, 380.0 + 60.0 * i)
		s["worm_hurt_%d" % (i + 1)] = v.call_voice(140 + i, 0.3, 500.0 - 60.0 * i, 260.0, 0.6)
	s["bug_alert"] = v.call_voice(150, 0.45, 1400.0, 3200.0, 0.15)
	s["bug_death"] = v.crunch(151, 900.0)
	s["worm_alert"] = v.call_voice(152, 0.6, 900.0, 300.0, 0.85)
	s["worm_death"] = v.crunch(153, 260.0)
	# Skill sounds (x, 18 Dec 2026, SkillFx).
	s["skill_dash"] = v.skill_dash(160)
	s["skill_ping"] = v.skill_ping(161)
	s["skill_sweep"] = v.skill_sweep(162)
	s["skill_wall"] = v.skill_wall(163)
	s["skill_kill"] = v.skill_kill(164)
	return s


## The finishing pass for a one-shot (x 19 Dec 2026): lower, darker, impacts with a body,
## everything in a small dark room. Loops and region beds keep their sound.
static func profile_for(name: String) -> Dictionary:
	if name.begins_with("hit") or name.begins_with("slash") or name.begins_with("kill") \
			or name.begins_with("boom") or name.begins_with("lash"):
		return {"pitch": 0.8, "body": [70.0, 0.45], "lowpass": 4000.0, "drive": 1.6,
			"room": [0.16, 0.4]}
	if name.begins_with("swing") or name.begins_with("dodge"):
		return {"pitch": 0.85, "lowpass": 3500.0, "room": [0.12, 0.3]}
	if name.begins_with("step"):
		return {"pitch": 0.85, "body": [60.0, 0.25], "lowpass": 2500.0}
	if name.begins_with("worm"):
		return {"pitch": 0.9, "body": [55.0, 0.3], "lowpass": 3000.0, "room": [0.14, 0.5]}
	if name.begins_with("bug"):
		return {"pitch": 0.85, "lowpass": 5000.0, "room": [0.1, 0.3]}
	if name.begins_with("hurt"):
		return {"pitch": 0.9, "body": [80.0, 0.3], "lowpass": 4500.0, "drive": 1.3}
	return {"pitch": 0.9, "lowpass": 5000.0, "room": [0.18, 0.5]}  # skills


## Loops: creature idles and one drone bed per region.
func _beds() -> Dictionary:
	var s := {}
	s["bug_chitter"] = _loopify(v.chitter(160, 3.0, 3200.0), 0.05)
	s["worm_hiss"] = _loopify(v.call_voice(161, 3.0, 2500.0, 2500.0, 0.97), 0.4)
	# name: [root Hz, noise colour Hz, glitch blips]
	var regions := {
		"hub": [55.0, 400.0, 2], "memory": [65.4, 900.0, 4], "network": [73.4, 2200.0, 8],
		"storage": [49.0, 250.0, 3], "core": [41.2, 600.0, 10], "quarantine": [58.3, 1400.0, 12],
	}
	for region: String in regions:
		var r: Array = regions[region]
		s["amb_" + region] = _loopify(v.drone(170 + r[2], 8.0, r[0], r[1], r[2]), 0.5)
	return s


## Cross-fades the last `fade` seconds into the start and cuts them off: a seamless loop.
func _loopify(buf: PackedFloat32Array, fade: float) -> PackedFloat32Array:
	var n := int(fade * RATE)
	var keep := buf.size() - n
	for i in n:
		var k := float(i) / n
		buf[i] = buf[i] * k + buf[keep + i] * (1.0 - k)
	buf.resize(keep)
	return buf


func _write(name: String, buf: PackedFloat32Array, peak: float, quality: int, wav_dir: String, ffmpeg: String) -> void:
	Synth.normalize(buf, peak)
	var wav := wav_dir.path_join(name + ".wav")
	var ogg := ProjectSettings.globalize_path(OUT_DIR + name + ".ogg")
	var code := Synth.write_ogg(buf, RATE, wav, ogg, ffmpeg, quality)  # built-in encoder: stereo only
	print("%s: %.2f s (ffmpeg %d)" % [name, buf.size() / float(RATE), code])
