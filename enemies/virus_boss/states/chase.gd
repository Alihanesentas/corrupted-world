extends VirusState
## Walks to the player and starts a melee swing once in reach and the cooldown is over.
## The boss always knows where the player is inside the closed arena (no losing sight);
## Perception still runs for the debug view and line-of-sight checks.


func exit() -> void:
	super()
	boss.navigation.stop()


func physics_update(delta: float) -> void:
	var target := boss.target()
	if target == null:
		boss.navigation.stop()
		return
	var attack := boss.melee_attack()
	var reach := attack.reach if attack != null else 3.0
	if boss.flat_distance_to(target.global_position) > reach * boss.reach_margin:
		boss.navigation.go_to(target.global_position, boss.chase_speed())
		return
	boss.navigation.stop()
	boss.face(target.global_position, delta)
	if boss.attack_cooldown_left <= 0.0:
		request(&"Melee")
