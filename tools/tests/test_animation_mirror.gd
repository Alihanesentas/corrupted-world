extends SceneTree
## Headless test for AnimationMirror: in the mirrored clip each bone is where
## its twin was in the original, reflected across the body's middle (x -> -x).
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_animation_mirror.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

const MODEL := preload("res://assets/models/quaternius/ual2_standard.glb")
const CLIPS: Array[StringName] = [&"Sword_Regular_A", &"Sword_Regular_C", &"Sword_Dash_RM"]
const PAIRS := [["hand_r", "hand_l"], ["foot_l", "foot_r"], ["Head", "Head"], ["lowerarm_r", "lowerarm_l"]]

var failures := 0


func _init() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		failures += 1


func _pose_at(player: AnimationPlayer, skeleton: Skeleton3D, clip: StringName, t: float, bone: String) -> Vector3:
	player.play(clip)
	player.seek(t, true)
	return skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin


func _run() -> void:
	var model: Node3D = MODEL.instantiate()
	root.add_child(model)
	var player: AnimationPlayer = model.find_child("AnimationPlayer", true, false)
	var skeleton: Skeleton3D = model.find_child("Skeleton3D", true, false)
	var prefix := String(player.get_node(player.root_node).get_path_to(skeleton))
	var mirrored := AnimationLibrary.new()
	for clip in CLIPS:
		mirrored.add_animation(clip, AnimationMirror.mirror(player.get_animation(clip), skeleton, prefix))
	player.add_animation_library(&"mirror", mirrored)

	for clip in CLIPS:
		var length := player.get_animation(clip).length
		_check("%s keeps its length" % clip, is_equal_approx(player.get_animation("mirror/" + clip).length, length))
		var start := _pose_at(player, skeleton, "mirror/" + clip, 0.0, "hand_l")
		var middle := _pose_at(player, skeleton, "mirror/" + clip, length * 0.5, "hand_l")
		_check("%s mirrored hand really moves" % clip, start.distance_to(middle) > 0.3)
		var worst := 0.0
		for i in 9:
			var t := length * i / 8.0
			for pair in PAIRS:
				var a := _pose_at(player, skeleton, clip, t, pair[0])
				var b := _pose_at(player, skeleton, "mirror/" + clip, t, pair[1])
				worst = maxf(worst, b.distance_to(Vector3(-a.x, a.y, a.z)))
		print("  %s worst error %.4f m" % [clip, worst])
		_check("%s twins sit at the reflected spots" % clip, worst < 0.02)

	print("animation mirror: %d failure(s)" % failures)
	quit(1 if failures > 0 else 0)
