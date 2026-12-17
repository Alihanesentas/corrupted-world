extends Node3D
## Tab screen test (7.5): the real player in the hub with the HUD and the ASCII filter (F2).
## debug_add_xp (K) gives xp_per_press XP; debug_spend_integrity / _power / _clock (7, 8, 9)
## only mark Memory / Network / Storage repaired (skills unlock on the screen, no point is
## spent); debug_kill (F4) kills the player (the screen must not open then).
## The info line shows what the stats really did to the player, outside the screen.

@export var player: Player
@export var info: Label
## XP per debug_add_xp press (50 = exactly level 1 -> 2).
@export var xp_per_press: int = 50

const REGION_KEYS: Dictionary[StringName, StringName] = {
	&"debug_spend_integrity": &"memory",
	&"debug_spend_power": &"network",
	&"debug_spend_clock": &"storage",
}


func _ready() -> void:
	Progression.reset()
	RegionState.reset()
	Progression.stats.changed.connect(_refresh.call_deferred)
	Events.xp_changed.connect(func(_c: int, _n: int, _l: int) -> void: _refresh.call_deferred())
	Events.player_health_changed.connect(func(_c: int, _m: int) -> void: _refresh.call_deferred())
	_refresh.call_deferred()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"debug_add_xp"):
		Progression.add_xp(xp_per_press)
		return
	for action: StringName in REGION_KEYS:
		if event.is_action_pressed(action):
			Events.region_repaired.emit(REGION_KEYS[action])
			return
	if event.is_action_pressed(&"debug_kill"):
		player.health.kill()


func _refresh() -> void:
	info.text = "LV%d  points %d  |  HP %d/%d  speed %.2f m/s  damage x%.2f\n[Tab] screen  [K] +%d XP  [7] Memory  [8] Network  [9] Storage  [F2] ASCII  [F4] die" % [
		Progression.level, Progression.unspent_points,
		player.health.current_hp, player.health.max_hp, player.max_speed,
		Progression.stats.damage_multiplier(), xp_per_press]
