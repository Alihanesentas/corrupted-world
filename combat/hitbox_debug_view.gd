class_name HitboxDebugView
extends Node3D
## Draws a Hitbox's shapes as see-through red while it is active, so reach and
## timing can be checked in play. The `debug_hitboxes` action (F3) switches the
## drawing on and off for every hitbox at once. Hitbox adds one to itself.

## Shared by all views, so one key press shows every hitbox.
static var enabled: bool = false
static var _toggled_frame: int = -1

## Colour of an active hitbox (see-through).
@export var active_color: Color = Color(1.0, 0.15, 0.2, 0.45)

var _hitbox: Hitbox
## One mesh per CollisionShape3D of the hitbox, same order.
var _shapes: Array[CollisionShape3D] = []
var _meshes: Array[MeshInstance3D] = []


func _ready() -> void:
	_hitbox = get_parent() as Hitbox
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = active_color
	material.no_depth_test = true  # visible through walls and the player model
	for child in _hitbox.get_children():
		var shape := child as CollisionShape3D
		if shape == null:
			continue
		var mesh := MeshInstance3D.new()
		mesh.material_override = material
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shape.add_child(mesh)  # follows the shape's transform
		_shapes.append(shape)
		_meshes.append(mesh)
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	# Every view gets the event; only the first one in this frame flips the flag.
	if event.is_action_pressed("debug_hitboxes") and _toggled_frame != Engine.get_process_frames():
		_toggled_frame = Engine.get_process_frames()
		enabled = not enabled


func _process(_delta: float) -> void:
	_refresh()


func _refresh() -> void:
	var show := enabled and _hitbox != null and _hitbox.is_active()
	for i in _meshes.size():
		_meshes[i].visible = show
		if show:
			_fit(_meshes[i], _shapes[i].shape)


## Makes the mesh match the shape's current size (attacks resize their shapes).
func _fit(mesh_instance: MeshInstance3D, shape: Shape3D) -> void:
	if shape is BoxShape3D:
		var box := mesh_instance.mesh as BoxMesh
		if box == null:
			box = BoxMesh.new()
			mesh_instance.mesh = box
		box.size = (shape as BoxShape3D).size
	elif shape is CapsuleShape3D:
		var capsule := mesh_instance.mesh as CapsuleMesh
		if capsule == null:
			capsule = CapsuleMesh.new()
			mesh_instance.mesh = capsule
		capsule.radius = (shape as CapsuleShape3D).radius
		capsule.height = (shape as CapsuleShape3D).height
	elif shape is SphereShape3D:
		var sphere := mesh_instance.mesh as SphereMesh
		if sphere == null:
			sphere = SphereMesh.new()
			mesh_instance.mesh = sphere
		sphere.radius = (shape as SphereShape3D).radius
		sphere.height = sphere.radius * 2.0
