class_name SkillEffect
extends Node3D
## Base for what one skill does (7.3). A child of PlayerSkills; PlayerSkills calls run()
## when `skill` fires. Node3D so hitboxes under it move with the player.

## The skill this node carries out.
@export var skill: SkillData

## Set by PlayerSkills before the first run.
var player: Player


## Starts the effect. The cooldown and the "may it fire" checks are already done.
func run() -> void:
	pass


## False when the effect has nothing to act on now (Kill -9 with no enemy in front), so
## PlayerSkills refuses the press (&"no_target") and the cooldown does not start.
func can_run() -> bool:
	return true


## Writes skill.attack's numbers to `hitbox`. With scale_by_power the damage grows with
## the Power stat, like the player's own hits (PlayerStatLink).
func load_attack(hitbox: Hitbox, scale_by_power: bool = true) -> void:
	var attack := skill.attack
	if attack == null:
		return
	hitbox.damage = Progression.stats.scale_damage(attack.damage) if scale_by_power else attack.damage
	hitbox.knockback = attack.knockback
	hitbox.hit_stop = attack.hit_stop
	hitbox.shake = attack.shake


## Switches `hitbox` on for `seconds` of game time. One switch-on hits each target once.
func pulse(hitbox: Hitbox, seconds: float) -> void:
	hitbox.set_active(true)
	await get_tree().create_timer(seconds, false, true).timeout
	hitbox.set_active(false)
