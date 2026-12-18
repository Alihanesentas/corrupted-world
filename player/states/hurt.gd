extends PlayerState
## A short flinch after taking a hit (x, 18 Dec 2026). For `hurt_time` seconds the player cannot
## attack, dodge or jump, and the knockback from the hit plays out. A swing that was going is cut.
## It is what makes a hit cost something besides HP: trading blows with a Bug loses the trade.
## Entered from Player._on_hurt only on the ground and only from Idle, Move or Attack, so it
## never cuts a dodge, a takedown or a fall.

@export var hurt_time: float = 0.2

var _left: float = 0.0


func enter(_previous: StringName, _data: Dictionary) -> void:
	_left = hurt_time
	player.combat.cancel_attack()


func physics_update(delta: float) -> void:
	_left -= delta
	player.accelerate(Vector3.ZERO, delta)
	player.apply_gravity(delta)
	player.move()
	if _left > 0.0:
		return
	if not player.is_on_floor():
		request(&"Fall")
	elif player.input_direction() != Vector3.ZERO:
		request(&"Move")
	else:
		request(&"Idle")
