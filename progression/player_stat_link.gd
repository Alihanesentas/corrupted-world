class_name PlayerStatLink
extends Node
## Applies the player's StatBlock to the player body (7.2), without changes to player/:
## Integrity -> HealthComponent.max_hp, Clock -> Player.max_speed, Power -> the hit's
## damage, right after PlayerCombat.attack_started (the combat code has just written the
## attack's base damage to the hitbox; the hit lands later). Clock also speeds up hits
## (PlayerCombat.attack_speed, x 19 Dec 2026), and the perks (PerkBook) scale all three.
## Progression adds one as a child of each player that enters the tree, so it goes away
## with that player and its signal links with it.

var player: Player
var stats: StatBlock

## The player's own top speed before Clock, read once.
var _base_speed: float = 0.0


func _ready() -> void:
	if not player.is_node_ready():
		await player.ready
	_base_speed = player.max_speed
	stats.changed.connect(apply)
	player.combat.attack_started.connect(_on_attack_started)
	apply()


## Writes max HP and top speed from the stats. Raised max HP is given as HP too, so a
## new Integrity point is felt at once; the HUD hears it through PlayerLife (healed).
func apply() -> void:
	var health := player.health
	var gain := stats.max_hp() - health.max_hp
	health.max_hp = stats.max_hp()
	if gain > 0:
		health.heal(gain)  # does nothing while dead; respawn fills to the new max
	elif gain < 0:
		health.current_hp = mini(health.current_hp, health.max_hp)
		Events.player_health_changed.emit(health.current_hp, health.max_hp)
	player.max_speed = _base_speed * stats.speed_multiplier() * PerkBook.move_speed()
	player.combat.attack_speed = stats.speed_multiplier() * PerkBook.attack_speed()


func _on_attack_started(attack: AttackData) -> void:
	# Same choice as PlayerCombat: cable moves use the cable hitbox.
	var box: Hitbox = player.combat.cable_hitbox \
		if attack.cable_move != AttackData.CableMove.NONE else player.combat.hitbox
	if box:
		var perk := PerkBook.damage_scale(player.combat.tracker.step, randf())
		box.damage = maxi(roundi(stats.scale_damage(attack.damage) * perk), 1)
