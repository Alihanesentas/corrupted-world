class_name HitBurst
extends Node3D
## One hit's effect, spawned at the contact point: a quick flash, sparks, and
## "data blood" (red/magenta glyph chunks) sprayed away from the attacker, which
## leaves short-lived stains on the floor. Frees itself when all of it is gone.
## Facing: local +Z is the spray direction (setup() turns the node).

@export var flash: MeshInstance3D
@export var sparks: CPUParticles3D
@export var blood: CPUParticles3D

@export_group("Flash")
@export var flash_time: float = 0.12
@export var flash_size: float = 1.2

@export_group("Stains")
## Stains per strength point.
@export var stains_per_hit: int = 6
## Stains land this far along the spray direction (per strength point).
@export var stain_spread: float = 1.0
@export var stain_size: Vector2 = Vector2(0.2, 0.6)
@export var stain_color: Color = Color(0.92, 0.14, 0.13, 0.9)
## Seconds a stain stays before it has faded out.
@export var stain_time: float = 4.0
## Collision mask for the floor ray (world = 1).
@export_flags_3d_physics var floor_mask: int = 1

var _strength: float = 1.0
## Colours and drop count of the body that bleeds (2.5); set before adding the burst.
## Null keeps the scene's own colours.
var palette: BloodPalette


## Call before adding the burst to the level root: places it (world space)
## and scales it: strength 1 = a normal hit, more = a kill.
func setup(point: Vector3, direction: Vector3, strength: float) -> void:
	_strength = strength
	var facing := Basis.IDENTITY
	var flat := Vector3(direction.x, 0.0, direction.z)
	if flat.length_squared() > 0.0001:
		facing = Basis.looking_at(-flat.normalized())  # +Z along the spray
	transform = Transform3D(facing, point)


func _ready() -> void:
	var drops := _strength
	if palette:
		blood.color_ramp = palette.spray_ramp()
		stain_color = palette.stain_color
		drops *= palette.amount
	sparks.amount = maxi(int(sparks.amount * _strength), 1)
	blood.amount = maxi(int(blood.amount * drops), 1)
	sparks.emitting = true
	blood.emitting = true
	_play_flash()
	_spawn_stains.call_deferred()  # rays need the physics space
	var life := maxf(blood.lifetime, stain_time) + 0.2
	get_tree().create_timer(life).timeout.connect(queue_free)


func _play_flash() -> void:
	flash.scale = Vector3.ONE * 0.3
	var size := flash_size * sqrt(_strength)
	var tween := create_tween().set_parallel()
	tween.tween_property(flash, "scale", Vector3.ONE * size, flash_time)
	tween.tween_property(flash, "transparency", 1.0, flash_time).from(0.0)


## Flat red splats on the floor along the spray, fading out over stain_time.
func _spawn_stains() -> void:
	var count := int(stains_per_hit * _strength)
	var space := get_world_3d().direct_space_state
	for i in count:
		var along := randf_range(0.2, stain_spread * _strength)
		var offset := global_basis * Vector3(randf_range(-0.4, 0.4) * along, 0.0, along)
		var from := global_position + offset + Vector3.UP * 0.5
		var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 3.0, floor_mask)
		var hit := space.intersect_ray(query)
		if hit:
			_add_stain(hit.position + Vector3.UP * 0.01)


func _add_stain(at: Vector3) -> void:
	var stain := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	var side := randf_range(stain_size.x, stain_size.y)
	plane.size = Vector2(side, side * randf_range(0.5, 1.0))
	var material := StandardMaterial3D.new()
	material.albedo_color = stain_color
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.emission_enabled = true
	material.emission = stain_color * 0.6
	plane.material = material
	stain.mesh = plane
	stain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(stain)
	stain.global_position = at
	stain.global_rotation = Vector3(0.0, randf() * TAU, 0.0)
	# Stay solid for most of the time, then fade.
	var tween := stain.create_tween()
	tween.tween_interval(stain_time * 0.6)
	tween.tween_property(material, "albedo_color:a", 0.0, stain_time * 0.4)
