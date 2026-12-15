extends WormState
## The end: the Worm leaves its swarm (its place in the ring and any bite turn go to the
## others), stops sensing, moving, biting and alarming, tells the game it was killed
## (Events.enemy_killed) and leaves the scene after remove_delay. No way out of this state.
## ModelReaction tips the model over meanwhile.


func enter(_previous: StringName, _data: Dictionary) -> void:
	swarm.leave(worm)
	worm.navigation.stop()
	worm.hitbox.set_active(false)
	worm.perception.process_mode = Node.PROCESS_MODE_DISABLED
	worm.alarm.enabled = false
	worm.hurtbox.set_deferred("monitoring", false)
	worm.collision_layer = 0
	var data := worm.data
	Events.enemy_killed.emit(data.id if data else &"worm", data.xp_reward if data else 0, worm.global_position)
	# It tips over first (ModelReaction), then shrinks away in the last shrink_time.
	var fade := worm.create_tween()
	fade.tween_interval(maxf(worm.remove_delay - worm.shrink_time, 0.0))
	fade.tween_property(worm.model, "scale", Vector3.ONE * 0.01, minf(worm.shrink_time, worm.remove_delay))
	fade.tween_callback(worm.queue_free)
