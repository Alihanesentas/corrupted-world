extends Node3D
## Progression test (7.2): the real player in the hub with a training dummy and the HUD.
## debug_add_xp (K) gives xp_per_press XP; debug_spend_integrity / _power / _clock (7, 8, 9)
## spend a point; debug_kill (F4) kills the player to see the new max HP after respawn.
## The info line shows level, points, stats and what they did to the player.
## No ASCII filter here, so the dummy's damage label (Label3D) stays readable.

@export var player: Player
@export var info: Label
## XP per debug_add_xp press (50 = exactly level 1 -> 2).
@export var xp_per_press: int = 50


func _ready() -> void:
	Progression.reset()
	Events.xp_changed.connect(func(_c: int, _n: int, _l: int) -> void: _refresh.call_deferred())
	Progression.stats.changed.connect(_refresh.call_deferred)
	Events.player_health_changed.connect(func(_c: int, _m: int) -> void: _refresh.call_deferred())
	_refresh.call_deferred()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"debug_add_xp"):
		Progression.add_xp(xp_per_press)
	elif event.is_action_pressed(&"debug_spend_integrity"):
		_spend(StatBlock.Stat.INTEGRITY)
	elif event.is_action_pressed(&"debug_spend_power"):
		_spend(StatBlock.Stat.POWER)
	elif event.is_action_pressed(&"debug_spend_clock"):
		_spend(StatBlock.Stat.CLOCK)
	elif event.is_action_pressed(&"debug_kill"):
		player.health.kill()


func _spend(stat: StatBlock.Stat) -> void:
	if not Progression.spend_point(stat):
		info.text += "\n> no unspent point"


func _refresh() -> void:
	var s := Progression.stats
	info.text = "LV%d  XP %d/%d  points %d\nINT %d  POW %d  CLK %d\nHP %d/%d  damage x%.2f  speed %.3f m/s\n[K] +%d XP  [7] INT  [8] POW  [9] CLK  [F4] die" % [
		Progression.level, Progression.xp, Progression.xp_to_next(), Progression.unspent_points,
		s.integrity, s.power, s.clock,
		player.health.current_hp, player.health.max_hp, s.damage_multiplier(), player.max_speed,
		xp_per_press]
