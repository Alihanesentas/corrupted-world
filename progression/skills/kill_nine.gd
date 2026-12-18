class_name KillNine
extends SkillEffect
## Kill -9 (skill 5, level 5): a heavy strike on the single nearest enemy in front of the
## player, toward the mouse aim. Like the Unix signal it is named after, it can end a
## process outright: an enemy at or under execute_ratio of its max HP takes damage equal
## to all the HP it has left, so it dies whatever its armour. The Virus boss is excluded
## from that (it only takes the normal hit). Otherwise the hit is skill.attack's 40,
## grown by Power.
## Finding the target: a physics query on the hurtbox layer inside `reach`, keeping only
## hurtboxes inside the front cone (cone_degrees wide in total) that are not the player's,
## then the nearest one. With no target can_run() is false, so PlayerSkills refuses the
## press and the long cooldown is not wasted.
## The Hitbox is top_level and tiny (0.1 m): it is moved onto the target hurtbox's centre
## and switched on once, so only that hurtbox overlaps it, and the damage, knockback, hit
## stop and the hit_landed signal go the usual Hitbox -> Hurtbox way.

@export var reach: float = 3.0
@export var cone_degrees: float = 90.0
@export_range(0.0, 1.0) var execute_ratio: float = 0.3
## Physics layer of hurtboxes (7).
@export_range(1, 32) var hurtbox_layer: int = 7
## How long the hitbox stays on (game seconds).
@export var active_time: float = 0.1
@export var flash_color: Color = Color(1.0, 0.2, 0.25)
## Real seconds the "kill -9" text floats over the target.
@export var tag_time: float = 0.8

@onready var _hitbox: Hitbox = $Hitbox
@onready var _tag: Label3D = $Tag

## Set by the last run: true when that strike was an execution.
var executed: bool = false


func _ready() -> void:
	_hitbox.top_level = true
	_tag.top_level = true
	_tag.visible = false


func can_run() -> bool:
	return find_target() != null


func run() -> void:
	var target := find_target()
	if target == null:
		return
	var aim := target.global_position - player.global_position
	aim.y = 0.0
	if aim.length_squared() > 0.0001:
		player.face_now(aim.normalized())
	load_attack(_hitbox)
	executed = can_execute(target)
	if executed:
		_hitbox.damage = maxi(_hitbox.damage, target.health.current_hp)
	_hitbox.global_position = target.global_position
	pulse(_hitbox, active_time)
	_show_tag(target)


## The nearest enemy hurtbox in front of the player within reach, or null.
func find_target() -> Hurtbox:
	var space := player.get_world_3d().direct_space_state
	var sphere := SphereShape3D.new()
	sphere.radius = reach
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = sphere
	query.transform = Transform3D(Basis.IDENTITY, player.global_position + Vector3.UP * 0.9)
	query.collision_mask = 1 << (hurtbox_layer - 1)
	query.collide_with_areas = true
	query.collide_with_bodies = false
	var facing := player.combat.aim_direction_free()
	facing.y = 0.0
	var best: Hurtbox = null
	var best_dist := INF
	for result in space.intersect_shape(query, 32):
		var hurtbox := result.collider as Hurtbox
		if hurtbox == null or hurtbox.health == null or hurtbox.health.is_dead():
			continue
		if hurtbox.owner == player or player.is_ancestor_of(hurtbox):
			continue
		var to := hurtbox.global_position - player.global_position
		to.y = 0.0
		var dist := to.length()
		if dist > reach:
			continue
		if dist > 0.01 and facing.length_squared() > 0.0001 \
				and rad_to_deg(facing.angle_to(to)) > cone_degrees * 0.5:
			continue
		if dist < best_dist:
			best_dist = dist
			best = hurtbox
	return best


## True when this target dies to the strike whatever its HP: low enough and not the boss.
func can_execute(target: Hurtbox) -> bool:
	if target.owner is VirusBoss:
		return false
	var health := target.health
	return health.current_hp <= int(health.max_hp * execute_ratio)


func _show_tag(target: Hurtbox) -> void:
	var body := target.owner as Node3D
	if body:
		var takedown := body.get_node_or_null(^"TakedownTarget") as TakedownTarget
		HitFlash.flash(takedown.visual if takedown and takedown.visual else body, flash_color, 0.3)
	_tag.text = "kill -9" if not executed else "kill -9  [terminated]"
	_tag.global_position = target.global_position + Vector3.UP * 1.6
	_tag.modulate.a = 1.0
	_tag.visible = true
	var tween := create_tween().set_ignore_time_scale()
	tween.tween_property(_tag, "global_position:y", _tag.global_position.y + 0.6, tag_time)
	tween.parallel().tween_property(_tag, "modulate:a", 0.0, tag_time).set_delay(tag_time * 0.4)
	tween.tween_callback(_tag.hide)
