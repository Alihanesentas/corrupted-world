## Draw Network's walkable tops and uphill markings only while the ASCII pass is visible.
extends Node3D

const BODY := preload("res://world/props/materials/prop_body.tres")
const RAMP := preload("res://world/props/styles/network_ramp.tres")
const UPPER := preload("res://world/props/styles/network_upper_path.tres")
const EDGE := preload("res://world/props/styles/network_path_edge.tres")
const LIFT := 0.008

@export_range(0.05, 0.3, 0.01) var edge_width: float = 0.15
@export_range(0.05, 0.2, 0.01) var threshold_width: float = 0.18
@export var chevron_size := Vector2(1.05, 0.56)
@export_range(0.08, 0.3, 0.01) var chevron_stroke: float = 0.22
@export var surface_energy: float = 0.48
@export var marking_energy: float = 0.85

@onready var _ramps: Node3D = $"../../Geometry/Ramps"
@onready var _platforms: Node3D = $"../../Geometry/Platforms"
@onready var _bodies: Node3D = $"../Structures/Bodies"


func _ready() -> void:
	# Batch by style once. The original CSG and its collision stay intact.
	var slopes := SurfaceTool.new()
	var marks := SurfaceTool.new()
	var decks := SurfaceTool.new()
	slopes.begin(Mesh.PRIMITIVE_TRIANGLES)
	marks.begin(Mesh.PRIMITIVE_TRIANGLES)
	decks.begin(Mesh.PRIMITIVE_TRIANGLES)
	for key: String in ["RampNorth", "RampSouth", "RampShortcut"]:
		var ramp := _ramps.get_node(key) as CSGBox3D
		var top := _top(ramp, ramp.size)
		var half := Vector2(ramp.size.x, ramp.size.z) * 0.5
		_rect(slopes, top, -half, half)
		_mark_ramp(marks, top.translated_local(Vector3.UP * LIFT), half)
	for key: String in ["BridgeNorth", "BridgeSouth", "BridgeEast", "BridgeShortcut", "ShortcutLedge"]:
		var platform := _platforms.get_node(key) as CSGBox3D
		var half := Vector2(platform.size.x, platform.size.z) * 0.5
		if key.begins_with("Bridge"):
			# Exclude the rails and the overlap with the adjoining platforms.
			half -= Vector2(0.1, 0.1)
		_rect(decks, _top(platform, platform.size), -half, half)
	for key: String in ["CenterTower", "RouterNorth", "RouterEast", "RouterSouth"]:
		var body := _bodies.get_node(key) as MeshInstance3D
		var size := (body.mesh as BoxMesh).size
		var half := Vector2(size.x, size.z) * 0.5
		_rect(decks, _top(body, size), -half, half)
	_build("Slopes", slopes, RAMP, surface_energy)
	_build("Decks", decks, UPPER, surface_energy)
	_build("Markings", marks, EDGE, marking_energy)
	_bind_scene.call_deferred()


func _bind_scene() -> void:
	var scene := get_tree().current_scene
	if scene != null:
		var post := scene.get_node_or_null(^"AsciiPost") as Node3D
		if post != null:
			bind_view(post)


func bind_view(post: Node3D) -> void:
	var sync := func() -> void: visible = post.is_visible_in_tree()
	post.visibility_changed.connect(sync)
	sync.call()


func _top(source: Node3D, size: Vector3) -> Transform3D:
	var frame := global_transform.affine_inverse() * source.global_transform
	return frame.translated_local(Vector3.UP * (size.y * 0.5 + LIFT))


func _mark_ramp(mesh: SurfaceTool, frame: Transform3D, half: Vector2) -> void:
	var x := half.x - edge_width
	var z := half.y - threshold_width
	_rect(mesh, frame, -half, Vector2(-x, half.y))
	_rect(mesh, frame, Vector2(x, -half.y), half)
	_rect(mesh, frame, Vector2(-x, -half.y), Vector2(x, -z))
	_rect(mesh, frame, Vector2(-x, z), Vector2(x, half.y))
	# Local -Z points uphill on all three ramps. Join both arms at the same tip.
	var wing := chevron_size.x * 0.5
	for i in range(-1, 2):
		var tip := i * half.y * 0.5 - (chevron_size.y + chevron_stroke) * 0.5
		var tail := tip + chevron_size.y
		_rect(mesh, frame, Vector2(-wing, tail), Vector2(0, tip + chevron_stroke), -chevron_size.y)
		_rect(mesh, frame, Vector2(0, tip), Vector2(wing, tail + chevron_stroke), chevron_size.y)


## A top-facing quad in the source's XZ plane, with an optional slope across X.
func _rect(mesh: SurfaceTool, frame: Transform3D, a: Vector2, b: Vector2, skew: float = 0.0) -> void:
	var p := frame * Vector3(a.x, 0, a.y)
	var q := frame * Vector3(b.x, 0, a.y + skew)
	var r := frame * Vector3(b.x, 0, b.y)
	var s := frame * Vector3(a.x, 0, b.y - skew)
	mesh.set_normal(frame.basis.y.normalized())
	for point: Vector3 in [p, q, r, p, r, s]:
		mesh.add_vertex(point)


func _build(label: String, surface: SurfaceTool, style: AsciiStyle, energy: float) -> void:
	# Keep the player cutout under bridges. Never edit the shared body material.
	var material := BODY.duplicate() as ShaderMaterial
	material.set_shader_parameter("emission_color", style.colour)
	material.set_shader_parameter("emission_energy", energy)
	var layer := MeshInstance3D.new()
	layer.name = label
	layer.mesh = surface.commit()
	layer.material_override = material
	layer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	layer.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	var tag := AsciiTag.new()
	tag.style = style
	layer.add_child(tag)
	add_child(layer)
