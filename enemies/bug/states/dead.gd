extends BugState
## The end: the Bug stops sensing, moving and biting, tells the game it was killed
## (Events.enemy_killed: XP, quests, sound) and leaves the scene after remove_delay.
## There is no way out of this state. The death animation comes with 5.7.


func enter(_previous: StringName, _data: Dictionary) -> void:
	bug.navigation.stop()
	bug.hitbox.set_active(false)
	# No more sight, hearing or hits; other bodies can walk through it.
	bug.perception.process_mode = Node.PROCESS_MODE_DISABLED
	bug.alarm.enabled = false
	bug.hurtbox.set_deferred("monitoring", false)
	bug.collision_layer = 0
	var data := bug.data
	Events.enemy_killed.emit(data.id if data else &"bug", data.xp_reward if data else 0, bug.global_position)
	# Shrink away as a stand-in for the death animation.
	var fade := bug.create_tween()
	fade.tween_property(bug.model, "scale", Vector3.ONE * 0.01, bug.remove_delay)
	fade.tween_callback(bug.queue_free)
