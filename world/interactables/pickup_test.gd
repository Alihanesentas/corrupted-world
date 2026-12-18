extends Node3D
## Pickup test (7.6): the real player in the hub with two XP and two heal pickups and the HUD.
## The player starts hurt (start_damage) so the heals can be taken. In this scene
## debug_add_xp (K) hurts the player by hurt_per_press (no new input action; skills_test
## reuses debug keys the same way); debug_kill (F4) kills the player to see that taken
## pickups stay taken after the respawn. The info line shows HP, XP and what was taken.

@export var player: Player
@export var info: Label
## Parent of the pickups; each one's collected signal is counted.
@export var pickups: Node3D
## Damage dealt once at start, so a heal is not refused at full health.
@export var start_damage: int = 60
## Damage per debug_add_xp press.
@export var hurt_per_press: int = 30

var _taken: PackedStringArray = []


func _ready() -> void:
	Progression.reset()
	for child in pickups.get_children():
		var pickup := child as PickupItem
		if pickup:
			pickup.collected.connect(_on_collected.bind(pickup.name))
	Events.xp_changed.connect(func(_c: int, _n: int, _l: int) -> void: _refresh.call_deferred())
	Events.player_health_changed.connect(func(_c: int, _m: int) -> void: _refresh.call_deferred())
	_hurt.call_deferred(start_damage)  # after the player's own _ready filled its health


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"debug_add_xp"):
		_hurt(hurt_per_press)
	elif event.is_action_pressed(&"debug_kill"):
		player.health.kill()


func _hurt(amount: int) -> void:
	player.health.take_damage(amount)
	_refresh.call_deferred()


func _on_collected(_player: Player, pickup_name: StringName) -> void:
	_taken.append(pickup_name)
	_refresh.call_deferred()


func _refresh() -> void:
	info.text = "HP %d/%d   LV%d  XP %d/%d\ntaken: %s\n[K] hurt %d   [F4] die" % [
		player.health.current_hp, player.health.max_hp,
		Progression.level, Progression.xp, Progression.xp_to_next(),
		", ".join(_taken) if not _taken.is_empty() else "-",
		hurt_per_press]
