class_name PickupItem
extends Area3D
## A pickup taken by touch (7.6): the player walks into it, _apply() gives the reward, then
## it shrinks away and frees itself. Taken once per run (dying does not bring it back; a new
## game reloads the scene). When _apply() refuses (e.g. full health) it stays for a later touch.
## Subclasses: XpPickup, HealPickup.

## The pickup was taken by `player`.
signal collected(player: Player)

## How much it gives (XP or HP); the subclass decides what it means.
@export var amount: int = 20
## The part that shrinks when taken (the spinning crystal or cross).
@export var visual: Node3D
## Seconds of the shrink before the pickup is freed.
@export var vanish_time: float = 0.25

var _taken: bool = false


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func is_taken() -> bool:
	return _taken


## Gives the reward to `player`. False when it cannot be used now, so the pickup stays.
func _apply(_player: Player) -> bool:
	return false


func _on_body_entered(body: Node3D) -> void:
	var player := body as Player
	if _taken or player == null:
		return
	if not _apply(player):
		return
	_taken = true
	set_deferred(&"monitoring", false)  # no second touch while it shrinks
	collected.emit(player)
	_vanish()


func _vanish() -> void:
	if visual == null or vanish_time <= 0.0:
		queue_free()
		return
	var tween := create_tween()
	tween.tween_property(visual, ^"scale", Vector3.ZERO, vanish_time) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tween.tween_callback(queue_free)
