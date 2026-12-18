class_name HitEffects
extends Node
## Put on anything that bleeds data when hit (dummy, enemies). Listens to its
## Hurtbox and spawns a HitBurst where the hit landed, sprayed away from the
## attacker; the killing hit gets a bigger one.

@export var hurtbox: Hurtbox
@export var health: HealthComponent
@export var burst_scene: PackedScene = preload("res://combat/vfx/hit_burst.tscn")
## Burst size for a normal hit and for the killing hit.
@export var hit_strength: float = 1.0
@export var kill_strength: float = 2.5
## Height of the burst above the hurtbox origin (about chest height).
@export var height_offset: float = 0.0


func _ready() -> void:
	hurtbox.hit.connect(_on_hit)


func _on_hit(hitbox: Hitbox) -> void:
	var target := hurtbox.global_position + Vector3.UP * height_offset
	var from := hitbox.global_position
	# Contact point: on the hurtbox side of the gap, at the target's height.
	var point := target.lerp(Vector3(from.x, target.y, from.z), 0.35)
	var dead := health != null and health.is_dead()
	var burst := burst_scene.instantiate() as HitBurst
	burst.setup(point, target - from, kill_strength if dead else hit_strength)
	burst.palette = BloodPalette.for_body(hurtbox)
	_world_parent().add_child(burst)


## Bursts live in the level, not on the victim, so they stay when it moves or dies.
func _world_parent() -> Node:
	var scene := get_tree().current_scene
	return scene if scene else get_tree().root
