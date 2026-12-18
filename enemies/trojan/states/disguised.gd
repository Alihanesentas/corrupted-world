extends TrojanState
## The trigger has handed the closed file to this instance.

func physics_update(_delta: float) -> void:
	request(&"Reveal")
