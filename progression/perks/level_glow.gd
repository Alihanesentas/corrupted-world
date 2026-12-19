class_name LevelGlow
extends Node3D
## Growth you can see (x 19 Dec 2026, decision 3a): a soft light on the player that grows a
## little with every level, and on a level up a burst: a ring of glyph sparks rushing out and
## a flash of light. The blade's trail grows with the level too (BladeTrail reads the level).
## Progression adds one to each player.

@export var color: Color = Color(0.55, 1.0, 0.65)
## Light energy added per level above 1.
@export var energy_per_level: float = 0.12
@export var burst_sparks: int = 18
@export var burst_radius: float = 2.6
@export var burst_time: float = 0.6

var _aura: OmniLight3D


func _ready() -> void:
	_aura = OmniLight3D.new()
	_aura.position.y = 1.0
	_aura.light_color = color
	_aura.omni_range = 2.6
	_aura.shadow_enabled = false
	add_child(_aura)
	Events.level_up.connect(_on_level_up)
	refresh()


## Aura energy for the current level (level 1: off).
func refresh() -> void:
	_aura.light_energy = energy_per_level * maxi(Progression.level - 1, 0)


func aura_energy() -> float:
	return _aura.light_energy


func _on_level_up(_new_level: int) -> void:
	refresh()
	burst()


## The level-up burst: sparks out in a ring, a flash that fades.
func burst() -> void:
	var flash := OmniLight3D.new()
	flash.position.y = 1.0
	flash.light_color = color
	flash.omni_range = 7.0
	flash.light_energy = 5.0
	add_child(flash)
	var tween := create_tween().set_parallel()
	tween.tween_property(flash, ^"light_energy", 0.0, burst_time)
	var mesh := QuadMesh.new()
	mesh.size = Vector2(0.18, 0.18)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.albedo_color = color
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for i in burst_sparks:
		var spark := MeshInstance3D.new()
		spark.mesh = mesh
		spark.material_override = material
		spark.position = Vector3(0, 0.9, 0)
		add_child(spark)
		var angle := TAU * i / burst_sparks
		var to := Vector3(cos(angle) * burst_radius, 0.9 + randf_range(-0.3, 0.6),
			sin(angle) * burst_radius)
		tween.tween_property(spark, ^"position", to, burst_time).set_ease(Tween.EASE_OUT)
		tween.tween_property(spark, ^"scale", Vector3.ONE * 0.1, burst_time)
	tween.chain().tween_callback(func() -> void:
		for child in get_children():
			if child != _aura:
				child.queue_free())
