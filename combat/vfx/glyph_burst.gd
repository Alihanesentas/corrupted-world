class_name GlyphBurst
extends CPUParticles3D
## A one-shot spray of small glowing chunks (x, 18 Dec 2026, SkillFx). The ASCII pass draws
## every chunk as a glyph, so a skill hit "throws characters". No blood and no floor
## stains (that is HitBurst's job). Builds itself in code and frees itself.

@export var tint: Color = Color(0.4, 0.9, 1.0)
## Chunk count before `strength` and seconds each chunk lives.
@export var base_amount: int = 18
@export var life: float = 0.55
@export var speed: float = 7.0
@export var chunk_size: float = 0.12

var _strength: float = 1.0


## Call before adding it to the level: where, which way the spray goes (zero = all around),
## how big (1 = a normal skill hit) and its colour.
func setup(point: Vector3, toward: Vector3, strength: float, color_: Color) -> void:
	_strength = strength
	tint = color_
	position = point
	var flat := Vector3(toward.x, 0.0, toward.z)
	if flat.length_squared() > 0.0001:
		direction = flat.normalized()
		spread = 55.0
	else:
		direction = Vector3.UP
		spread = 180.0


func _ready() -> void:
	var box := BoxMesh.new()
	box.size = Vector3.ONE * chunk_size
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.vertex_color_use_as_albedo = true
	box.material = material
	mesh = box
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	amount = maxi(int(base_amount * _strength), 1)
	lifetime = life
	one_shot = true
	explosiveness = 0.95
	initial_velocity_min = speed * 0.5
	initial_velocity_max = speed * (1.0 + 0.3 * _strength)
	gravity = Vector3(0.0, -9.0, 0.0)
	angular_velocity_min = -720.0
	angular_velocity_max = 720.0
	scale_amount_min = 0.6
	scale_amount_max = 1.0 + 0.5 * _strength
	var fade := Gradient.new()
	fade.set_color(0, Color(tint, 1.0))
	fade.set_color(1, Color(tint, 0.0))
	color_ramp = fade
	emitting = true
	finished.connect(queue_free)
