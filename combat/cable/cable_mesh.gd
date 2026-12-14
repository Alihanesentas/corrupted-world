class_name CableMesh
extends MeshInstance3D
## Draws a CableRope as a tube that thins toward the tip, rebuilt every frame
## from the rope's points: a ring of vertices around each point, joined to the
## next ring by quads. UV.y runs 0 (hand) to 1 (tip) for the cable shader.
## Also lights the cable up while its tip moves fast, and places the tip plug.

@export var rope: CableRope
## Tube radius at the hand and at the tip.
@export var radius_hand: float = 0.06
@export var radius_tip: float = 0.03
## Vertices per ring (6 reads as round from the high camera).
@export_range(3, 16) var sides: int = 6
@export var material: Material
## Optional node put on the tip, facing along the last segment (the plug).
@export var tip_node: Node3D

@export_group("Glow")
## Tip speed (m/s) at which the glow is full.
@export var glow_speed: float = 14.0
## How fast the glow fades after a swing (per second).
@export var glow_fade: float = 4.0

var _mesh := ImmediateMesh.new()
var _glow: float = 0.0
var _last_tip := Vector3.ZERO


func _ready() -> void:
	top_level = true  # rope points are world space
	global_transform = Transform3D.IDENTITY
	mesh = _mesh
	extra_cull_margin = 16384.0  # the mesh moves every frame; never cull it by a stale box
	if tip_node:
		tip_node.top_level = true


func _process(delta: float) -> void:
	_rebuild()
	_update_glow(delta)
	_place_tip_node()


## Glow follows the tip's speed up at once and fades down slowly.
func _update_glow(delta: float) -> void:
	if rope.points.is_empty() or delta <= 0.0:
		return
	var tip := rope.tip()
	var speed := tip.distance_to(_last_tip) / delta
	_last_tip = tip
	_glow = maxf(clampf(speed / glow_speed, 0.0, 1.0), _glow - glow_fade * delta)
	set_instance_shader_parameter(&"glow", _glow)


func _place_tip_node() -> void:
	var points := rope.points
	if tip_node == null or points.size() < 2:
		return
	var tip := points[points.size() - 1]
	var along := (tip - points[points.size() - 2]).normalized()
	if along == Vector3.ZERO:
		along = Vector3.DOWN
	var helper := Vector3.UP if absf(along.dot(Vector3.UP)) < 0.9 else Vector3.RIGHT
	var side := along.cross(helper).normalized()
	# The plug's -Z looks along the cable, so its length sits on the last segment.
	tip_node.global_transform = Transform3D(Basis(side, (-along).cross(side), -along), tip)


func _rebuild() -> void:
	_mesh.clear_surfaces()
	var points := rope.points
	if points.size() < 2:
		return
	var rings: Array[PackedVector3Array] = []
	for i in points.size():
		rings.append(_ring(points, i))
	var last := float(points.size() - 1)
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, material)
	for i in points.size() - 1:
		var a := rings[i]
		var b := rings[i + 1]
		var va := i / last
		var vb := (i + 1) / last
		for s in sides:
			var n := (s + 1) % sides
			var ua := float(s) / sides
			var ub := float(s + 1) / sides
			_quad([a[s], a[n], b[n], b[s]], [points[i], points[i + 1]],
				[Vector2(ua, va), Vector2(ub, va), Vector2(ub, vb), Vector2(ua, vb)])
	_mesh.surface_end()


## Ring of vertices around point i, perpendicular to the cable there.
func _ring(points: PackedVector3Array, i: int) -> PackedVector3Array:
	var ahead := points[mini(i + 1, points.size() - 1)]
	var behind := points[maxi(i - 1, 0)]
	var along := (ahead - behind).normalized()
	if along == Vector3.ZERO:
		along = Vector3.DOWN
	# Any vector not parallel to the cable gives the ring's two side axes.
	var helper := Vector3.UP if absf(along.dot(Vector3.UP)) < 0.9 else Vector3.RIGHT
	var side := along.cross(helper).normalized()
	var up := side.cross(along)
	var radius := lerpf(radius_hand, radius_tip, float(i) / (points.size() - 1))
	var ring := PackedVector3Array()
	for s in sides:
		var angle := TAU * s / sides
		ring.append(points[i] + (side * cos(angle) + up * sin(angle)) * radius)
	return ring


## Two triangles from corners a0 a1 b1 b0 (a = ring at centre ca, b = at cb).
## Normals point away from the cable's centre line.
func _quad(corners: Array, centres: Array, uvs: Array) -> void:
	for k in [0, 3, 2, 0, 2, 1]:
		var centre: Vector3 = centres[0] if k < 2 else centres[1]
		_mesh.surface_set_normal((corners[k] - centre).normalized())
		_mesh.surface_set_uv(uvs[k])
		_mesh.surface_add_vertex(corners[k])
