class_name VirusGroundTell
extends Node3D
## The Virus boss's danger area on the floor during a wind-up (x, 18 Dec 2026: B2a). A flat
## red shape shows exactly where the hit lands: the swing's box in front of the boss, the
## lunge's lane, or the pulse's circle. It fills up until the hit and is gone when the hit
## comes out. A child of the boss, so it turns with the boss while the boss aims.
## The ASCII pass draws it as red glyphs on the floor; no texture is needed.

## Area kinds the boss asks for.
const SWING := &"swing"
const LUNGE := &"lunge"
const RING := &"ring"

@export var color: Color = Color(1.0, 0.12, 0.08)
## Opacity at the start and at the end of the wind-up.
@export_range(0.0, 1.0) var start_alpha: float = 0.15
@export_range(0.0, 1.0) var end_alpha: float = 0.55
## Flickers per second while it fills up.
@export var pulse_rate: float = 6.0
## Height above the boss's feet, so it does not fight with the floor.
@export var lift: float = 0.06
## Width of the lunge's lane, in metres (about the boss's body).
@export var lunge_width: float = 3.0

var _mesh: MeshInstance3D
var _material: StandardMaterial3D
var _time: float = 0.0
var _length: float = 1.0
var _kind: StringName = &""


func _ready() -> void:
	_material = StandardMaterial3D.new()
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_material.no_depth_test = false
	_mesh = MeshInstance3D.new()
	_mesh.name = "Area"
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mesh.material_override = _material
	_mesh.visible = false
	add_child(_mesh)
	set_process(false)


## Swing: a box `width` wide from the body's front out to `reach` (the hitbox's size).
func show_swing(seconds: float, reach: float, width: float) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(width, reach)
	quad.orientation = PlaneMesh.FACE_Y
	_show(SWING, quad, Vector3(0, lift, -reach * 0.5), seconds)


## Lunge: a lane straight ahead, `length` metres long.
func show_lunge(seconds: float, length: float) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(lunge_width, length)
	quad.orientation = PlaneMesh.FACE_Y
	_show(LUNGE, quad, Vector3(0, lift, -length * 0.5), seconds)


## Pulse: a disc of `radius` around the boss.
func show_ring(seconds: float, radius: float) -> void:
	var disc := CylinderMesh.new()
	disc.top_radius = radius
	disc.bottom_radius = radius
	disc.height = 0.02
	disc.radial_segments = 48
	disc.rings = 1
	_show(RING, disc, Vector3(0, lift, 0), seconds)


## The hit came out or the move was cut short.
func clear() -> void:
	_kind = &""
	_mesh.visible = false
	set_process(false)


## The area kind on show (empty when none), for tests and the debug label.
func showing() -> StringName:
	return _kind


## Size of the shown shape on the floor (x = width, y = length), for tests.
func shown_size() -> Vector2:
	if _mesh.mesh is QuadMesh:
		return (_mesh.mesh as QuadMesh).size
	if _mesh.mesh is CylinderMesh:
		var r := (_mesh.mesh as CylinderMesh).top_radius
		return Vector2(r * 2.0, r * 2.0)
	return Vector2.ZERO


func _show(kind: StringName, mesh: Mesh, at: Vector3, seconds: float) -> void:
	_kind = kind
	_mesh.mesh = mesh
	_mesh.position = at
	_mesh.visible = true
	_time = 0.0
	_length = maxf(seconds, 0.05)
	set_process(true)
	_update()


func _process(delta: float) -> void:
	_time += delta
	_update()


func _update() -> void:
	var fill := clampf(_time / _length, 0.0, 1.0)
	var flicker := 0.8 + 0.2 * sin(_time * TAU * pulse_rate)
	_material.albedo_color = Color(color, lerpf(start_alpha, end_alpha, fill) * flicker)
