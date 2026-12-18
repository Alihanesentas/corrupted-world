extends TrojanState
## Shut down once and report the kill through the shared reward signal.

func enter(_previous: StringName, _data: Dictionary) -> void:
	trojan.navigation.stop()
	trojan.perception.process_mode = Node.PROCESS_MODE_DISABLED
	trojan.hurtbox.set_deferred("monitoring", false)
	trojan.collision_layer = 0
	Events.enemy_killed.emit(trojan.data.id, trojan.data.xp_reward, trojan.global_position)
	var collapse := trojan.create_tween()
	collapse.tween_property(trojan.model, "scale", Vector3.ONE * 0.01, trojan.collapse_time)
	collapse.tween_callback(trojan.queue_free)
