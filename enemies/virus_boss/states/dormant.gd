extends VirusState
## Before the fight: the boss stands still at its spot and ignores everything until the
## arena calls VirusBoss.start_fight() (the player stepped in, the door shut). Also where a
## reset fight goes back to after the player dies.


func enter(_previous: StringName, _data: Dictionary) -> void:
	boss.navigation.stop()
	boss.hitbox.set_active(false)
	listen(boss.fight_started, _on_fight_started)


func _on_fight_started() -> void:
	request(&"Chase")
