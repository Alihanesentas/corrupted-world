extends SceneTree
## Headless test for the sound finishing pass (tools/music/sfx_master.gd, x 19 Dec 2026):
## pitching down lengthens a sound, the low-pass makes it darker, the room adds a tail, and a
## hit's profile ends up much darker than the raw sound.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_sfx_master.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

const Master := preload("res://tools/music/sfx_master.gd")
const MakeSfx := preload("res://tools/make_sfx.gd")
const RATE := 44100
const EXPECTED_CHECKS := 4

var failures := 0
var checks := 0


func _init() -> void:
	var noise := PackedFloat32Array()
	noise.resize(RATE / 4)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in noise.size():
		noise[i] = rng.randf_range(-1.0, 1.0) * (1.0 - float(i) / noise.size())
	_check("pitch 0.8 makes it 25 % longer",
		Master.pitch(noise, 0.8).size() == int(noise.size() / 0.8))
	_check("the low-pass darkens it",
		Master.brightness(Master.lowpass(noise, RATE, 3000.0)) < Master.brightness(noise) * 0.5)
	_check("the room adds a tail", Master.room(noise, RATE, 0.2, 0.4).size() > noise.size())
	var hit := Master.process(noise, RATE, MakeSfx.profile_for("hit_1"))
	_check("a hit comes out far darker (%.2f -> %.2f)" % [Master.brightness(noise),
		Master.brightness(hit)], Master.brightness(hit) < Master.brightness(noise) * 0.4)
	_check("all %d checks ran (got %d)" % [EXPECTED_CHECKS, checks], checks == EXPECTED_CHECKS)
	print("RESULT: ", "OK" if failures == 0 else "%d FAILED" % failures)
	quit(1 if failures > 0 else 0)


func _check(label: String, ok: bool) -> void:
	checks += 1
	if not ok:
		failures += 1
	print("PASS  " if ok else "FAIL  ", label)
