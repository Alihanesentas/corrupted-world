extends SceneTree
## Headless test for the combo rule (4.5): chains, links at each step, the end
## of a combo and reset. Pure data, no scene.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_combo_tracker.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

var failures := 0


func _init() -> void:
	_run()
	print("combo: %d failure(s)" % failures)
	quit(1 if failures > 0 else 0)


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		failures += 1


func _attack(id: StringName) -> AttackData:
	var a := AttackData.new()
	a.id = id
	return a


## Weapon `prefix` with chain prefix_c1.. and links prefix_l1..
func _weapon(prefix: String, chain_len: int, link_len: int) -> WeaponData:
	var w := WeaponData.new()
	w.id = StringName(prefix)
	for i in chain_len:
		w.chain.append(_attack(StringName("%s_c%d" % [prefix, i + 1])))
	for i in link_len:
		w.links.append(_attack(StringName("%s_l%d" % [prefix, i + 1])))
	return w


## Presses each weapon in order and returns the hit ids ("-" = combo over).
func _play(tracker: ComboTracker, presses: Array[WeaponData]) -> String:
	var ids: PackedStringArray = []
	for w in presses:
		var a := tracker.next_attack(w)
		if a == null:
			ids.append("-")
			continue
		ids.append(a.id)
		tracker.advance(w)
	return " ".join(ids)


func _run() -> void:
	var blade := _weapon("blade", 5, 3)
	var cable := _weapon("cable", 4, 3)
	var t := ComboTracker.new()

	_check("fresh combo opens with chain[0]", t.next_attack(blade).id == &"blade_c1")
	_check("asking does not advance", t.step == 0 and t.next_attack(cable).id == &"cable_c1")

	_check("same button walks the chain", _play(t, [blade, blade, blade, blade, blade]) == "blade_c1 blade_c2 blade_c3 blade_c4 blade_c5")
	_check("chain end closes the combo", t.next_attack(blade) == null)
	t.reset()
	_check("reset starts over", t.step == 0 and t.next_attack(blade).id == &"blade_c1")

	_check("switch after hit 1 uses link 1", _play(t, [blade, cable]) == "blade_c1 cable_l1")
	_check("staying after a link continues the chain at the step", _play(t, [cable]) == "cable_c3")
	t.reset()
	_check("switch after hit 2 uses link 2", _play(t, [blade, blade, cable]) == "blade_c1 blade_c2 cable_l2")
	t.reset()
	_check("switching back and forth", _play(t, [cable, blade, cable, blade]) == "cable_c1 blade_l1 cable_l2 blade_l3")
	_check("no link left closes the combo", t.next_attack(cable) == null)
	t.reset()
	_check("left-left-right differs from left-right-right",
		_play(t, [blade, blade, cable]) != _play(ComboTracker.new(), [blade, cable, cable]))
	_check("null weapon (empty slot) gives nothing", t.next_attack(null) == null)
