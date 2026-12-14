extends SceneTree
## Headless test for the cable rope (4.5): hangs at its length, keeps its
## spacing, trails a moving hand, stays above the floor, follows a pinned tip
## and a length change. Steps are run by hand, not by the physics loop.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_cable_rope.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

const DT := 1.0 / 60.0

var failures := 0
var rope: CableRope
var hand: Node3D


func _init() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		failures += 1


func _steps(n: int, floor_y: float = -INF) -> void:
	for i in n:
		rope.step(DT, floor_y)


func _total_length() -> float:
	var sum := 0.0
	for i in rope.point_count - 1:
		sum += rope.points[i].distance_to(rope.points[i + 1])
	return sum


func _worst_spacing_error() -> float:
	var worst := 0.0
	for i in rope.point_count - 1:
		var d := rope.points[i].distance_to(rope.points[i + 1])
		worst = maxf(worst, absf(d - rope.segment_length()) / rope.segment_length())
	return worst


func _run() -> void:
	hand = Node3D.new()
	root.add_child(hand)
	hand.global_position = Vector3(0, 2, 0)
	rope = CableRope.new()
	rope.anchor = hand
	rope.length = 1.0
	root.add_child(rope)
	rope.set_physics_process(false)  # this test drives step() itself

	_steps(120)
	var hang := rope.tip() - hand.global_position
	_check("hangs straight down", absf(hang.x) < 0.02 and absf(hang.z) < 0.02)
	_check("hangs at its length", absf(-hang.y - 1.0) < 0.05)
	_check("keeps the spacing (stretch < 5 %, invisible at this size)", _worst_spacing_error() < 0.05)
	_check("point 0 sits on the hand", rope.points[0].is_equal_approx(hand.global_position))

	# Hand moves: the tip trails behind, then swings back under the hand.
	hand.global_position.x += 0.5
	_steps(1)
	_check("tip trails a moving hand", rope.tip().x < hand.global_position.x - 0.3)
	_steps(240)
	_check("settles under the hand again", absf(rope.tip().x - hand.global_position.x) < 0.03)

	# Floor half a metre below the hand: no point goes through it.
	var floor_y := hand.global_position.y - 0.5
	_steps(60, floor_y)
	var lowest := INF
	for p in rope.points:
		lowest = minf(lowest, p.y)
	_check("stays above the floor", lowest >= floor_y)
	_check("extra cable lies on the floor", absf(rope.tip().y - floor_y) < 0.06)

	# Pinned tip (an attack): the tip is exactly on the target.
	var target := hand.global_position + Vector3(0, 0, 4)
	rope.length = 4.0
	rope.tip_pinned = true
	rope.tip_target = target
	_steps(30)
	_check("pinned tip sits on the target", rope.tip().is_equal_approx(target))
	var mid := rope.points[rope.point_count / 2]
	_check("pulled straight between hand and target", absf(mid.x - hand.global_position.x) < 0.05 and mid.z > 1.5 and mid.z < 2.5)

	# Soft hold (whip feel): the tip does not jump to a new target, it gets there over steps.
	var side_target := hand.global_position + Vector3(3, 0, 2.5)
	rope.tip_stiffness = 0.3
	rope.tip_target = side_target
	_steps(1)
	_check("soft tip lags behind a moved target", rope.tip().distance_to(side_target) > 0.5)
	_steps(60)
	_check("soft tip reaches the target in time", rope.tip().distance_to(side_target) < 0.1)
	rope.tip_stiffness = 1.0

	# Released and shortened: back to a 1 m hanging cable.
	rope.tip_pinned = false
	rope.length = 1.0
	_steps(240)
	_check("length change takes effect", absf(_total_length() - 1.0) < 0.05)

	print("cable rope: %d failure(s)" % failures)
	quit(1 if failures > 0 else 0)
