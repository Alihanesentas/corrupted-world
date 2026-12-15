class_name HealthComponent
extends Node
## Holds hit points for its owner (player, enemy, boss). Only counts and reports:
## what happens on damage or death (animation, XP, game over) is up to the owner,
## which listens to the signals below.

signal damaged(current_hp: int, max_hp: int)
signal healed(current_hp: int, max_hp: int)
signal died

@export var max_hp: int = 100
## Seconds after a hit during which further damage is ignored (i-frames).
## Player uses a short window so one attack cannot hit twice; enemies use 0.
@export var invulnerable_time: float = 0.0

var current_hp: int
var _invulnerable_until_ms: int = 0


func _ready() -> void:
	current_hp = max_hp


func is_dead() -> bool:
	return current_hp <= 0


## Returns true if the damage was applied (false while dead or invulnerable).
func take_damage(amount: int, _source: Node = null) -> bool:
	if amount <= 0 or is_dead() or _is_invulnerable():
		return false
	current_hp = maxi(current_hp - amount, 0)
	_invulnerable_until_ms = Time.get_ticks_msec() + int(invulnerable_time * 1000.0)
	damaged.emit(current_hp, max_hp)
	if current_hp == 0:
		died.emit()
	return true


## Empties the HP at once, past i-frames (falling out of the world, 4.9).
func kill() -> void:
	if is_dead():
		return
	current_hp = 0
	damaged.emit(current_hp, max_hp)
	died.emit()


func heal(amount: int) -> void:
	if amount <= 0 or is_dead():
		return
	current_hp = mini(current_hp + amount, max_hp)
	healed.emit(current_hp, max_hp)


## Full reset, used on respawn.
func reset() -> void:
	current_hp = max_hp
	_invulnerable_until_ms = 0
	healed.emit(current_hp, max_hp)


## Ignores damage for `seconds` from now (dodge i-frames). Never shortens a
## window that is already running.
func make_invulnerable(seconds: float) -> void:
	_invulnerable_until_ms = maxi(_invulnerable_until_ms, Time.get_ticks_msec() + int(seconds * 1000.0))


func _is_invulnerable() -> bool:
	return Time.get_ticks_msec() < _invulnerable_until_ms
