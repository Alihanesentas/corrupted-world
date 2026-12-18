extends SceneTree
## Headless test for the blood palettes (2.5, x 17 Dec 2026: more blood, light red, a palette
## per enemy): BloodPalette.for_body() finds the Bug, Worm and Virus palettes from the body or
## any node it owns, and the default for anything else; every palette is a light red; a
## HitBurst takes the palette's spray ramp, stain colour and drop count.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_blood_palette.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

const EXPECTED_CHECKS := 12

var failures := 0
var checks := 0


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var palette_script: GDScript = load("res://combat/vfx/blood/blood_palette.gd")
	var palette_set: Resource = load("res://combat/vfx/blood/palettes.tres")
	var bug: Node = load("res://enemies/bug/bug.tscn").instantiate()
	var worm: Node = load("res://enemies/worm/worm.tscn").instantiate()
	var virus: Node = load("res://enemies/virus_boss/virus_boss.tscn").instantiate()

	print("-- lookup")
	var bug_palette: Resource = palette_script.for_body(bug)
	var worm_palette: Resource = palette_script.for_body(worm)
	var virus_palette: Resource = palette_script.for_body(virus)
	var fallback: Resource = palette_script.for_body(Node3D.new())
	_check("bug body gets the bug palette", bug_palette == palette_set.by_enemy[&"bug"])
	_check("worm body gets the worm palette", worm_palette == palette_set.by_enemy[&"worm"])
	_check("virus body gets the virus palette", virus_palette == palette_set.by_enemy[&"virus"])
	_check("anything else gets the default", fallback == palette_set.default_palette)
	var hurtboxes := bug.find_children("*", "Hurtbox", true, false)
	_check("a node the bug owns finds the bug palette", hurtboxes.size() > 0
		and palette_script.for_body(hurtboxes[0]) == bug_palette)
	_check("palettes differ per enemy", worm_palette.spray_mid != bug_palette.spray_mid
		and virus_palette.spray_mid != bug_palette.spray_mid)

	print("-- light red")
	var all_light := true
	for palette in [palette_set.default_palette, bug_palette, worm_palette, virus_palette]:
		var start: Color = palette.spray_start
		var stain: Color = palette.stain_color
		if start.r < 0.95 or start.r < start.g * 1.8 or stain.r < 0.85 or palette.chunk_color.r < 0.9:
			all_light = false
	_check("every palette is a light red", all_light)
	_check("worm and virus bleed more than the bug", worm_palette.amount > bug_palette.amount
		and virus_palette.amount > worm_palette.amount)

	print("-- burst")
	var plain: Node = _burst(null)
	var worm_burst: Node = _burst(worm_palette)
	var ramp: Gradient = worm_burst.blood.color_ramp
	_check("burst uses the palette's spray colours", ramp.colors[0].is_equal_approx(worm_palette.spray_start)
		and ramp.colors[2].is_equal_approx(worm_palette.spray_end))
	_check("burst uses the palette's stain colour", worm_burst.stain_color.is_equal_approx(worm_palette.stain_color))
	_check("worm burst throws more drops", worm_burst.blood.amount > plain.blood.amount)

	bug.free()
	worm.free()
	virus.free()
	_check("all %d checks ran" % EXPECTED_CHECKS, checks + 1 == EXPECTED_CHECKS)
	print("RESULT: %s" % ("OK" if failures == 0 else "%d FAILED" % failures))
	quit(1 if failures else 0)


func _burst(palette: Resource) -> Node:
	var burst: Node3D = load("res://combat/vfx/hit_burst.tscn").instantiate()
	burst.setup(Vector3.ZERO, Vector3.FORWARD, 1.0)
	burst.palette = palette
	root.add_child(burst)
	return burst


func _check(label: String, ok: bool) -> void:
	checks += 1
	if ok:
		print("PASS ", label)
	else:
		failures += 1
		print("FAIL ", label)
