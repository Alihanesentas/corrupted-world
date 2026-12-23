@tool
class_name HubLedPosts
extends Node3D
## LED signal posts at the foot of the Hub's ring wall (y 23 Dec 2026; they replace the scrap
## camp's amber lamp): a thin metal post on a chip-black foot, a green status ring and a cyan
## LED head with a soft pulsing light. Each post has a thin collider, so nobody walks through it
## and the walk-map bake sees it. Built at load time, never saved.

const META := &"hub_led_post"

## Post feet in Hub space: at the foot of the ring wall (14.3 m out), at least 3 m from any
## exit's edge (114° and 336° clockwise from north), never on a path.
@export var spots: PackedVector3Array = [Vector3(13.06, 0.0, 5.82), Vector3(-5.82, 0.0, -13.06)]
@export var height: float = 2.2
@export var collider_radius: float = 0.18
@export var light_color: Color = Color(0.3, 0.95, 1.0)
## Light pulse: energy = base ± swing, speed in radians per second.
@export var light_base: float = 0.7
@export var light_swing: float = 0.25
@export var pulse_speed: float = 2.2

@export_group("Materials")
@export var foot_material: Material = preload("res://world/props/materials/hub/hub_ic.tres")
@export var post_material: Material = preload("res://world/props/materials/hub/hub_heatsink.tres")
@export var ring_material: Material = preload("res://world/props/materials/hub/hub_led_green.tres")
@export var head_material: Material = preload("res://world/props/materials/hub/hub_led_cyan.tres")

var _lights: Array[OmniLight3D] = []
var _time: float = 0.0


func _ready() -> void:
	for child in get_children(true):
		if child.has_meta(META):
			child.queue_free()
	_lights.clear()
	for spot in spots:
		_add_post(spot)


func _process(delta: float) -> void:
	_time += delta
	for light in _lights:
		light.light_energy = light_base + light_swing * sin(_time * pulse_speed)


## Number of posts built (the test reads it).
func post_count() -> int:
	return _lights.size()


func _add_post(spot: Vector3) -> void:
	var post := StaticBody3D.new()
	post.name = "LedPost%d" % (_lights.size() + 1)
	post.position = spot
	post.collision_layer = 1
	post.collision_mask = 0
	post.set_meta(META, true)
	var foot := BoxMesh.new()
	foot.size = Vector3(0.36, 0.12, 0.36)
	_mesh(post, foot, foot_material, 0.06)
	_mesh(post, _cylinder(0.045, height), post_material, height * 0.5)
	_mesh(post, _cylinder(0.07, 0.06), ring_material, 1.2)
	_mesh(post, _cylinder(0.1, 0.14), head_material, height + 0.07)
	var shape := CollisionShape3D.new()
	var cylinder := CylinderShape3D.new()
	cylinder.radius = collider_radius
	cylinder.height = height
	shape.shape = cylinder
	shape.position.y = height * 0.5
	post.add_child(shape)
	var light := OmniLight3D.new()
	light.position.y = height + 0.1
	light.light_color = light_color
	light.light_energy = light_base
	light.omni_range = 4.0
	post.add_child(light)
	_lights.append(light)
	# A normal child (not internal), so the walk-map bake parses its collider.
	add_child(post)


func _mesh(parent: Node3D, mesh: Mesh, material: Material, y: float) -> void:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position.y = y
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)


func _cylinder(radius: float, length: float) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = length
	mesh.radial_segments = 12
	return mesh
