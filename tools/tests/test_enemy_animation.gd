extends SceneTree
## Headless test for enemy animation (5.7): EnemyAnimator follows the body's real speed
## (Idle / Walk / Run blend and clip pace) and mirrors the state machine (Attack, Hit, Death);
## ModelReaction squashes and tips over the Worm, which has no such clips.
## The enemies stand alone (no map): their navigation does not move them and their state
## machine is paused, so the test sets the body speed and the state itself.
## Run from the repo root:
##   "$GODOT" --headless --path . --script tools/tests/test_enemy_animation.gd
## Prints PASS/FAIL per check and exits with 1 if anything failed.

## Every _check below; fewer means a script error skipped some.
const EXPECTED_CHECKS := 23

var failures := 0
var checks := 0


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	await _test_bug()
	await _test_worm()
	_check("all %d checks ran (got %d)" % [EXPECTED_CHECKS, checks], checks == EXPECTED_CHECKS)
	print("RESULT: ", "OK" if failures == 0 else "%d FAILED" % failures)
	quit(1 if failures > 0 else 0)


func _check(label: String, ok: bool) -> void:
	checks += 1
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failures += 1


## Loaded at run time, so the Events autoload exists before the enemy scripts compile.
func _spawn(path: String) -> CharacterBody3D:
	var enemy := (load(path) as PackedScene).instantiate() as CharacterBody3D
	root.add_child(enemy)
	await process_frame
	await process_frame
	# The test drives speed and state by hand: navigation leaves the body alone.
	var navigation := enemy.get_node("EnemyNavigation") as EnemyNavigation
	navigation.stop()
	navigation.movement_enabled = false
	enemy.get_node("StateMachine").process_mode = Node.PROCESS_MODE_DISABLED
	return enemy


## Holds a flat speed (m/s) on the body for a second, so the eased blend catches up.
func _run_at(enemy: CharacterBody3D, speed: float, frames: int = 60) -> void:
	enemy.velocity = Vector3(speed, 0.0, 0.0)
	for i in frames:
		await physics_frame
	await process_frame


func _param(animator: EnemyAnimator, name: String) -> float:
	return animator.animation_tree.get("parameters/%s" % name)


func _go_to_state(enemy: CharacterBody3D, state: StringName) -> void:
	(enemy.get_node("StateMachine") as StateMachine).transition_to(state, {})
	await process_frame
	await process_frame


func _test_bug() -> void:
	print("-- Bug")
	var bug := await _spawn("res://enemies/bug/bug.tscn")
	var animator := bug.get_node("EnemyAnimator") as EnemyAnimator
	var model := bug.get_node("BugModel") as Node3D
	var player := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var attack_data := (bug.get("data") as EnemyData).attack
	var clip_length := player.get_animation(&"Attack").length

	var all_found := true
	for clip in [animator.idle_clip, animator.walk_clip, animator.run_clip, animator.attack_clip, animator.hit_clip, animator.death_clip]:
		all_found = all_found and player.has_animation(clip)
	_check("all six Bug clips exist in the model", all_found)
	_check("animation tree built and active", animator.animation_tree != null and animator.animation_tree.active)

	await _run_at(bug, 0.0)
	_check("standing: blend at Idle (%.2f m/s)" % animator.blend_speed(), animator.blend_speed() < animator.idle_max_speed)
	_check("standing: normal pace", is_equal_approx(_param(animator, "Speed/scale"), 1.0))

	# A few frames after a sudden start the shown speed is on its way, not there (smooth blend).
	bug.velocity = Vector3(3.8, 0.0, 0.0)
	for i in 3:
		await physics_frame
	_check("sudden start is eased (%.2f m/s after 3 frames)" % animator.blend_speed(), animator.blend_speed() > 0.1 and animator.blend_speed() < 2.5)

	await _run_at(bug, 1.8)
	_check("patrol speed: blend at full Walk (%.2f)" % _param(animator, "Locomotion/blend_position"), absf(_param(animator, "Locomotion/blend_position") - 1.8) < 0.1)
	await _run_at(bug, 3.8)
	_check("chase speed: blend at full Run (%.2f)" % _param(animator, "Locomotion/blend_position"), absf(_param(animator, "Locomotion/blend_position") - 3.8) < 0.1)
	_check("pace capped at max_playback_scale (%.2f)" % _param(animator, "Speed/scale"), is_equal_approx(_param(animator, "Speed/scale"), animator.max_playback_scale))
	_check("pace grows with speed below the cap", animator.playback_scale(0.5) < animator.playback_scale(0.8))

	await _go_to_state(bug, &"Attack")
	_check("Attack state shows Attack", animator.current_action() == &"Attack")
	var attack_node := (animator.animation_tree.tree_root as AnimationNodeBlendTree).get_node(&"AttackClip") as AnimationNodeAnimation
	_check("bite clip stretched to attack.duration (%.2f s)" % attack_node.timeline_length, is_equal_approx(attack_node.timeline_length, attack_data.duration))
	_check("the model's own Attack clip is unchanged", is_equal_approx(player.get_animation(&"Attack").length, clip_length))
	await _go_to_state(bug, &"Hit")
	_check("Hit state shows Hit", animator.current_action() == &"Hit")
	await _go_to_state(bug, &"Chase")
	_check("back to moving shows Move", animator.current_action() == &"Move")
	await _go_to_state(bug, &"Dead")
	_check("Dead state shows Death (TurnOff)", animator.current_action() == &"Death")
	bug.queue_free()
	await process_frame


func _test_worm() -> void:
	print("-- Worm")
	var worm := await _spawn("res://enemies/worm/worm.tscn")
	var animator := worm.get_node("EnemyAnimator") as EnemyAnimator
	var reaction := worm.get_node("ModelReaction") as ModelReaction
	var model := worm.get_node("WormModel") as Node3D

	await _run_at(worm, 1.5)
	_check("wander speed: Walk at normal pace (%.2f)" % _param(animator, "Speed/scale"), absf(_param(animator, "Speed/scale") - 1.0) < 0.05)
	_check("no Run clip: Walk plays faster at run speed (%.2f)" % animator.playback_scale(3.4), animator.playback_scale(3.4) > 2.0)

	# The Attack state dashes first: no bite clip until the bite really starts.
	await _go_to_state(worm, &"Attack")
	_check("dash keeps Move", animator.current_action() == &"Move")
	worm.call("start_bite")
	await process_frame
	await process_frame
	_check("bite_started shows Attack", animator.current_action() == &"Attack")

	# No Hit clip: the model squashes instead (tween stepped by hand, not by the clock).
	(worm.get_node("StateMachine") as StateMachine).transition_to(&"Hit", {})
	reaction._tween.custom_step(reaction.squash_time * 0.35)
	_check("hit squashes the model (y scale %.2f)" % model.scale.y, model.scale.y < 0.8)
	await process_frame
	await process_frame
	_check("no Hit clip: stays on Move", animator.current_action() == &"Move")

	# No death clip: the pose freezes and the model tips over.
	await _go_to_state(worm, &"Dead")
	_check("dead: pose frozen", is_zero_approx(_param(animator, "Speed/scale")))
	reaction._tween.custom_step(reaction.topple_time)
	var up := model.global_basis.y.normalized()
	_check("dead: tipped onto its side (up.y %.2f)" % up.y, absf(up.y) < 0.1)
	worm.queue_free()
	await process_frame
