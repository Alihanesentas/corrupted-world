class_name PerkLink
extends Node
## The perks that react to events on the player (x 19 Dec 2026): Checksum heals on kills,
## Redundancy saves one fatal hit per life, Hardened Kernel gives back 15% of each hit,
## Overclock speeds the player up after a dodge. The rest are read where they apply
## (PlayerStatLink: damage, attack and move speed; PlayerSkills: cooldowns; TakedownTarget:
## threshold). Progression adds one to each player, beside its PlayerStatLink.

const CHECKSUM_HEAL := 4
const HARDENED_SHARE := 0.15

var player: Player
var stat_link: PlayerStatLink

var _last_hp: int = 0
var _redundancy_used: bool = false


func _ready() -> void:
	if not player.is_node_ready():
		await player.ready
	_last_hp = player.health.current_hp
	player.health.damaged.connect(_on_damaged)
	player.health.healed.connect(func(hp: int, _max: int) -> void: _last_hp = hp)
	player.dodged.connect(_on_dodged)
	Events.enemy_killed.connect(_on_enemy_killed)
	Events.player_respawned.connect(func(_p: Vector3) -> void:
		_redundancy_used = false
		_last_hp = player.health.current_hp)


func _on_damaged(current: int, max_hp: int) -> void:
	var lost := maxi(_last_hp - current, 0)
	_last_hp = current
	if current == 0 and PerkBook.has(&"redundancy") and not _redundancy_used:
		# Runs inside take_damage, before it checks for death: 1 HP means no death.
		_redundancy_used = true
		player.health.current_hp = 1
		_last_hp = 1
		player.health.healed.emit(1, max_hp)
		UiSfx.play(&"glitch", -6.0)
		return
	if current > 0 and lost > 0 and PerkBook.has(&"hardened_kernel"):
		player.health.heal(maxi(roundi(lost * HARDENED_SHARE), 1))


func _on_enemy_killed(_id: StringName, _xp: int, _position: Vector3) -> void:
	if PerkBook.has(&"checksum") and not player.health.is_dead():
		player.health.heal(CHECKSUM_HEAL)


func _on_dodged() -> void:
	if not PerkBook.has(&"overclock"):
		return
	PerkBook.overclock_until_ms = Time.get_ticks_msec() + int(PerkBook.OVERCLOCK_SECONDS * 1000.0)
	_reapply()
	await get_tree().create_timer(PerkBook.OVERCLOCK_SECONDS + 0.02).timeout
	_reapply()


func _reapply() -> void:
	if stat_link and is_instance_valid(stat_link):
		stat_link.apply()
