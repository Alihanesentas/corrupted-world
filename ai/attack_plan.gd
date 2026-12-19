class_name AttackPlan
extends RefCounted
## Which attack an enemy throws next, and whether a hit may break its wind-up (x, 18 Dec 2026).
##
## Every `heavy_every`-th attack is the enemy's heavy attack (EnemyData.heavy_attack): a longer
## orange "!!" tell, more damage and a lunge at the start of the active frames. It is the attack
## the player is meant to dodge, not trade blows with.
## The plan also owns the enemy's one hitbox: before each attack it writes that attack's damage,
## knockback and box size into it, so the light and heavy attack share the same nodes.
##
## Wind-up armor: once an enemy is in its Attack state, a normal hit still hurts (damage, blood,
## flash) but no longer cancels the attack. Only a hit carrying BREAKS_ARMOR (the perfect-dodge
## counter) staggers it. That is what makes button mashing through a bite stop working.

## Meta key on a Hitbox: hits from it stagger an enemy even mid-attack.
const BREAKS_ARMOR := &"breaks_armor"

var data: EnemyData
var hitbox: Hitbox
var shape: CollisionShape3D
## Attacks thrown since the last heavy one.
var _count: int = 0


func _init(data_: EnemyData, hitbox_: Hitbox, shape_: CollisionShape3D) -> void:
	data = data_
	hitbox = hitbox_
	shape = shape_
	if shape != null and shape.shape is BoxShape3D:
		# Own copy: the shape resource is shared by every instance of the scene.
		shape.shape = shape.shape.duplicate()
	_apply(current())


## The attack the enemy will throw next (decides reach in Chase and the tell in Attack).
func current() -> AttackData:
	if data == null:
		return null
	return data.heavy_attack if is_heavy() else data.attack


func is_heavy() -> bool:
	return data != null and data.heavy_attack != null and data.heavy_every > 0 \
		and _count >= data.heavy_every - 1


## Call when an attack starts: puts its numbers into the hitbox.
func begin() -> AttackData:
	var attack := current()
	_apply(attack)
	return attack


## Call when an attack ends (finished or cut short): counts it and picks the next.
func finish() -> void:
	_count = 0 if is_heavy() else _count + 1
	_apply(current())


## The push that throws the body forward when a heavy attack opens. Zero for light attacks.
func lunge_impulse(body: Node3D) -> Vector3:
	if not is_heavy() or data == null:
		return Vector3.ZERO
	var forward := -body.global_transform.basis.z
	forward.y = 0.0
	return forward.normalized() * data.heavy_lunge_speed


func _apply(attack: AttackData) -> void:
	if attack == null or hitbox == null:
		return
	hitbox.damage = data.scale_damage(attack.damage)
	hitbox.knockback = attack.knockback
	var box := shape.shape as BoxShape3D if shape != null else null
	if box != null:
		# The box runs from the body's centre forward (-Z) to the reach.
		box.size = Vector3(attack.width, box.size.y, attack.reach)
		shape.position.z = -attack.reach * 0.5


## True when a hit from `from` should stagger an enemy whose state is `state`.
## Mid-attack only an armor-breaking hit does; any other state always staggers.
static func staggers(state: StringName, from: Hitbox) -> bool:
	if state != &"Attack":
		return true
	return from != null and from.has_meta(BREAKS_ARMOR) and bool(from.get_meta(BREAKS_ARMOR))
