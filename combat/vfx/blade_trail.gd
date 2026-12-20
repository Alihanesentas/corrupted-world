class_name BladeTrail
extends MeshInstance3D
## Slash trail for the kill blade: each frame of a blade hit it remembers where
## the blade's base and tip are, and draws a ribbon through those pairs that
## fades out with age. Only around the hit's active window, so it marks the cut.

@export var combat: PlayerCombat
## Two points on the blade (children of the blade, so they follow the hand).
@export var base: Node3D
@export var tip: Node3D
@export var color: Color = Color(1.0, 0.9, 0.6, 0.9)
## Seconds a sample stays in the ribbon.
@export var trail_time: float = 0.15
## The ribbon starts this long before active_start and ends this long after active_end.
@export var margin: float = 0.05

var _mesh := ImmediateMesh.new()
var _material := StandardMaterial3D.new()
## Each sample: [base position, tip position, age in seconds].
var _samples: Array = []
var _attack: AttackData = null
var _t: float = 0.0


func _ready() -> void:
	top_level = true  # samples are world space
	global_transform = Transform3D.IDENTITY
	mesh = _mesh
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 16384.0
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_material.vertex_color_use_as_albedo = true
	combat.attack_started.connect(_on_attack_started)


func _on_attack_started(attack: AttackData) -> void:
	# Blade hits are the ones that are not cable hits.
	_attack = attack if attack.cable_move == AttackData.CableMove.NONE else null
	_t = 0.0


func _process(delta: float) -> void:
	for sample: Array in _samples:
		sample[2] += delta
	var life := trail_time * (1.0 + 0.5 * level_boost())
	_samples = _samples.filter(func(s: Array) -> bool: return s[2] < life)
	if _attack != null and combat.current == _attack:
		_t += delta * combat.time_scale
		if _t >= _attack.active_start - margin and _t <= _attack.active_end + margin:
			_samples.append([base.global_position, tip.global_position, 0.0])
	_rebuild()


## 0 at level 1, up to 0.8 at level 10: the trail lasts longer and glows stronger
## (x 19 Dec 2026, character growth 3a).
static func level_boost() -> float:
	# Looked up, not named: scripts that compile before the autoloads load this class too.
	var tree := Engine.get_main_loop() as SceneTree
	var prog := tree.root.get_node_or_null(^"Progression") if tree else null
	var level: int = prog.level if prog else 1
	return clampf(0.09 * (level - 1), 0.0, 0.8)


func _rebuild() -> void:
	_mesh.clear_surfaces()
	if _samples.size() < 2:
		return
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, _material)
	var life := trail_time * (1.0 + 0.5 * level_boost())
	var glow := 1.0 + level_boost()
	for sample: Array in _samples:
		var fade: float = clampf((1.0 - sample[2] / life) * glow, 0.0, 1.0)
		# Base end is fainter than the tip, like a real swing's arc.
		_mesh.surface_set_color(Color(color, color.a * fade * 0.2))
		_mesh.surface_add_vertex(sample[0])
		_mesh.surface_set_color(Color(color, color.a * fade))
		_mesh.surface_add_vertex(sample[1])
	_mesh.surface_end()
