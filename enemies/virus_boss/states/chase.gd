extends VirusState
## Walks to the player and asks VirusTactics every frame what to do: summon, glitch, a
## counter move against the learned weapon, a melee swing, or keep walking. The boss always
## knows where the player is inside the closed arena (no losing sight); Perception still
## runs for the debug view.


func exit() -> void:
	super()
	boss.navigation.stop()


func physics_update(delta: float) -> void:
	var target := boss.target()
	if target == null:
		boss.navigation.stop()
		return
	var distance := boss.flat_distance_to(target.global_position)
	var attack := boss.melee_attack()
	var in_reach := attack != null and distance <= attack.reach * boss.reach_margin
	# A Bug biting (or the gap after the last attack) holds every move back (B6 one queue).
	var action: StringName = &""
	if boss.may_strike():
		action = boss.tactics.next_action(boss.phases.phase, distance,
			boss.spawner.alive_minions(), in_reach and boss.attack_cooldown_left <= 0.0)
	if not action.is_empty():
		request(action)
		return
	if in_reach:
		boss.navigation.stop()
		boss.face(target.global_position, delta)
	else:
		boss.navigation.go_to(target.global_position, boss.chase_speed())
