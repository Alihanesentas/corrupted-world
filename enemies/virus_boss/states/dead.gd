extends VirusState
## The end of the fight: the boss stops moving, swinging and taking hits, and sends
## VirusBoss.defeated. The final sequence (slow motion, the boss breaking into glyphs,
## Victory) is the arena's job (9.4), so this state does not leave the scene itself.


func enter(_previous: StringName, _data: Dictionary) -> void:
	boss.navigation.stop()
	boss.hitbox.set_active(false)
	boss.perception.process_mode = Node.PROCESS_MODE_DISABLED
	boss.hurtbox.set_deferred("monitoring", false)
	var data := boss.data
	Events.enemy_killed.emit(data.id if data else &"virus", data.xp_reward if data else 0, boss.global_position)
	boss.defeated.emit()
