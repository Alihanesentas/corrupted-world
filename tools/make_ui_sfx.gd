extends SceneTree
## Writes the teaching chapters' interface sounds (12.18) with our own voices
## (tools/music/ui_voices.gd) into audio/sfx/ui/gen/. Kenney's CC0 versions of the same roles
## go in audio/sfx/ui/kenney/ with the same names, so audio/ui_sfx.gd can switch between the two.
## Separate from make_sfx.gd so the game's other sounds are not rewritten.
## Run from the repo root, then `--import`:
##   "$GODOT" --headless --path . --script tools/make_ui_sfx.gd -- [wav_dir] [ffmpeg]

const Synth := preload("res://tools/music/synth.gd")
const Voices := preload("res://tools/music/ui_voices.gd")
const Master := preload("res://tools/music/sfx_master.gd")
const RATE := 44100
const OUT_DIR := "res://audio/sfx/ui/gen/"
const QUALITY := 3

var v := Voices.new(RATE)


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var wav_dir: String = args[0] if args.size() > 0 else OS.get_user_data_dir() + "/ui_sfx_wav"
	var ffmpeg: String = args[1] if args.size() > 1 else "ffmpeg"
	DirAccess.make_dir_recursive_absolute(wav_dir)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var sounds := _shots()
	for name: String in sounds:
		# Darker and lower like the game's other sounds (x 19 Dec 2026); keys stay dry.
		var dry: bool = name.begins_with("key") or name.begins_with("toggle")
		sounds[name] = Master.process(sounds[name], RATE, {"pitch": 0.85, "lowpass": 3500.0}
			if dry else {"pitch": 0.85, "lowpass": 3800.0, "room": [0.12, 0.3]})
		Synth.normalize(sounds[name], 0.8)
		var wav := wav_dir.path_join(name + ".wav")
		var ogg := ProjectSettings.globalize_path(OUT_DIR + name + ".ogg")
		var code := Synth.write_ogg(sounds[name], RATE, wav, ogg, ffmpeg, QUALITY)
		print("%s: %.2f s (ffmpeg %d)" % [name, sounds[name].size() / float(RATE), code])
	quit()


## Role -> samples. Names match audio/ui_sfx.gd's roles; variants are role_1, role_2...
func _shots() -> Dictionary:
	var s := {}
	for i in 3:
		s["key_%d" % (i + 1)] = v.key(200 + i)
	for i in 2:
		s["toggle_%d" % (i + 1)] = v.toggle(210 + i)
	s["ok"] = v.ok(220)
	s["error"] = v.error(221)
	s["open"] = v.sweep(222, true)
	s["close"] = v.sweep(223, false)
	s["ping"] = v.ping(224)
	s["glitch"] = v.glitch(225)
	return s
