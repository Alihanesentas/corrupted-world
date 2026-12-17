class_name CombatChaos
extends Node
## The game's gore layer (x, 16 Dec 2026: hits must show, kills must be messy). Listens
## to every landed hit on Events, so no enemy scene needs its own effect nodes:
## - enemy hit: data blood sprays, the body flashes white and squashes;
## - enemy killed: a bigger spray, the body breaks into chunks (its TakedownTarget gives
##   the model, size and colour) and blows up (DataExplosion, which can chain);
## - takedown kill: the blast as well (the takedown breaks the body itself);
## - player hit: the player flashes red and bleeds a little.
## Bodies that carry their own HitEffects (the training dummy) only get the flash.

@export var camera_rig: CameraRig
@export var burst_scene: PackedScene = preload("res://combat/vfx/hit_burst.tscn")

@export_group("Hit")
## Blood burst size for a normal hit and for the killing one (1 = HitBurst default).
@export var hit_strength: float = 3.2
@export var kill_strength: float = 7.0
## Seconds the floor stains of hits and kills stay.
@export var stain_time: float = 10.0
@export var flash_color: Color = Color(1.0, 1.0, 1.0, 0.9)
@export var flash_time: float = 0.12
## How much a hit squashes the model (0.2 = 20 % flatter).
@export var squash: float = 0.22
@export var squash_time: float = 0.25

@export_group("Kill")
@export var explode_on_kill: bool = true
## Chunks the body breaks into.
@export var chunks: int = 45
## Blood rained around a blast (HitBurst strength).
@export var blast_blood: float = 6.0
## Delay before the body blows, in game seconds; staggers chain reactions.
@export_range(0.0, 0.5) var explode_delay: float = 0.06
## Extra camera shake for every blast.
@export_range(0.0, 1.0) var blast_shake: float = 0.4

@export_group("Player hurt")
@export var hurt_color: Color = Color(1.0, 0.05, 0.15, 0.9)
@export var hurt_strength: float = 0.8


func _ready() -> void:
	Events.hit_landed.connect(_on_hit_landed)
	Events.takedown_impact.connect(_on_takedown_impact)


## A takedown's killing blow breaks the body itself (TakedownTarget); it blows up here.
func _on_takedown_impact(position: Vector3, _strength: float, final: bool) -> void:
	if final and explode_on_kill:
		get_tree().create_timer(explode_delay).timeout.connect(_explode.bind(position))


func _on_hit_landed(hitbox: Hitbox, hurtbox: Hurtbox, killed: bool) -> void:
	var body := hurtbox.owner as Node3D
	if body == null:
		return
	if body.is_in_group(&"player"):
		_on_player_hurt(body, hitbox, hurtbox)
	elif body.is_in_group(&"enemy"):
		_on_enemy_hit(body, hitbox, hurtbox, killed)


func _on_enemy_hit(enemy: Node3D, hitbox: Hitbox, hurtbox: Hurtbox, killed: bool) -> void:
	var target := enemy.get_node_or_null(^"TakedownTarget") as TakedownTarget
	var model := target.visual if target else null
	HitFlash.flash(model, flash_color, flash_time)
	if enemy.get_node_or_null(^"HitEffects") == null:
		_bleed(hurtbox, hitbox, kill_strength if killed else hit_strength)
	if not killed:
		HitFlash.squash(model, squash, squash_time)
		return
	if target:
		_break_apart(target, hitbox)
	if explode_on_kill:
		var centre := target.global_position if target else hurtbox.global_position
		get_tree().create_timer(explode_delay).timeout.connect(_explode.bind(centre, BloodPalette.for_body(enemy)))


func _on_player_hurt(player: Node3D, hitbox: Hitbox, hurtbox: Hurtbox) -> void:
	HitFlash.flash(player.get_node_or_null(^"PlayerModel") as Node3D, hurt_color, flash_time * 2.0)
	_bleed(hurtbox, hitbox, hurt_strength)


## Blood from the contact point, sprayed away from the attacker.
func _bleed(hurtbox: Hurtbox, hitbox: Hitbox, strength: float) -> void:
	var target := hurtbox.global_position
	var from := hitbox.global_position
	var point := target.lerp(Vector3(from.x, target.y, from.z), 0.35)
	var burst := burst_scene.instantiate() as HitBurst
	burst.setup(point, target - from, strength)
	burst.stain_time = stain_time
	burst.palette = BloodPalette.for_body(hurtbox)
	_level().add_child(burst)


## The model vanishes and its chunks fly off away from the blow.
func _break_apart(target: TakedownTarget, hitbox: Hitbox) -> void:
	var model := target.visual
	if model == null or not model.visible:
		return  # a takedown already broke it
	var shatter := GlyphShatter.new()
	shatter.setup(model.global_position, target.body_size, target.global_position - hitbox.global_position,
			chunks, target.body_color)
	shatter.blood_color = BloodPalette.for_body(target).chunk_color
	_level().add_child(shatter)
	model.visible = false


func _explode(centre: Vector3, palette: BloodPalette = null) -> void:
	var blast := DataExplosion.new()
	blast.setup(centre, 1.0)
	_level().add_child(blast)
	# Blood rains around the blast, thrown a random way.
	var rain := burst_scene.instantiate() as HitBurst
	rain.setup(centre, Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU), blast_blood)
	rain.stain_time = stain_time
	rain.palette = palette
	_level().add_child(rain)
	if camera_rig:
		camera_rig.add_trauma(blast_shake)


## Effects live in the level, so they stay when the body is removed.
func _level() -> Node:
	var scene := get_tree().current_scene
	return scene if scene else get_tree().root
