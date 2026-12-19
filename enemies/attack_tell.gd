class_name AttackTell
extends Node3D
## Warns the player that this enemy is about to attack (x, 17 Dec 2026): during the wind-up
## the model glows red (a material overlay on its meshes) and a red "!" hangs above the head.
## The "!" is a 2D label on its own CanvasLayer, placed with unproject_position, so the ASCII
## pass does not swallow it (same as EnemyHealthBar). The enemy calls start(seconds) when the
## wind-up begins and stop() when the hit comes out or the attack is cut short.

## Meta another effect (HitFlash) keeps its own overlay under; it is put back after the tell.
const KEEP_OVERLAY_META := &"hit_flash_overlay"

## The model whose meshes glow. Set by the enemy.
@export var model: Node3D
## Height of the "!" above the enemy's feet, in metres (above the HP bar).
@export var head_offset: float = 2.5
## Canvas layer: same band as the HP bars, above the ASCII pass (10).
@export var layer: int = 15
@export var text: String = "!"
@export var font_size: int = 30
@export var outline_size: int = 8
@export var color: Color = Color(1.0, 0.15, 0.1)
## Overlay colour at the end of the wind-up (alpha is the glow strength).
@export var glow_color: Color = Color(1.0, 0.1, 0.05, 0.85)
## Glow pulses per second while it builds up.
@export var pulse_rate: float = 9.0
@export_group("Heavy")
## A heavy attack (only a dodge escapes it, x 18 Dec 2026) shows this text and colour instead.
@export var heavy_text: String = "!!"
@export var heavy_color: Color = Color(1.0, 0.55, 0.05)
@export var heavy_glow_color: Color = Color(1.0, 0.45, 0.0, 0.95)

var _glow: Color

var _layer: CanvasLayer
var _label: Label
var _material: StandardMaterial3D
var _meshes: Array[MeshInstance3D] = []
var _time: float = 0.0
var _length: float = 0.0


func _ready() -> void:
	position = Vector3.UP * head_offset
	_make_label()
	_material = StandardMaterial3D.new()
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_material.albedo_color = Color(glow_color, 0.0)
	set_process(false)


## Shows the tell for a wind-up of `seconds`; the glow builds up until the hit.
## `heavy` switches to the orange "!!" of an attack that only a dodge escapes.
func start(seconds: float, heavy: bool = false) -> void:
	_time = 0.0
	_glow = heavy_glow_color if heavy else glow_color
	_label.text = heavy_text if heavy else text
	_label.label_settings.font_color = heavy_color if heavy else color
	_length = maxf(seconds, 0.05)
	if _meshes.is_empty() and model != null:
		for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			_meshes.append(mesh)
	for mesh in _meshes:
		if is_instance_valid(mesh):
			mesh.material_overlay = _material
	_layer.visible = true
	set_process(true)
	_update()


func stop() -> void:
	if not is_processing():
		return
	set_process(false)
	_layer.visible = false
	var keep: Material = model.get_meta(KEEP_OVERLAY_META) if model != null and model.has_meta(KEEP_OVERLAY_META) else null
	for mesh in _meshes:
		if is_instance_valid(mesh) and mesh.material_overlay == _material:
			mesh.material_overlay = keep


func is_showing() -> bool:
	return is_processing()


func _process(delta: float) -> void:
	_time += delta
	_update()


func _update() -> void:
	var build := clampf(_time / _length, 0.0, 1.0)
	var pulse := 0.6 + 0.4 * sin(_time * TAU * pulse_rate)
	_material.albedo_color = Color(_glow, _glow.a * lerpf(0.35, 1.0, build) * pulse)
	_label.scale = Vector2.ONE * lerpf(0.8, 1.3, build)
	var camera := get_viewport().get_camera_3d()
	var on_screen := camera != null and not camera.is_position_behind(global_position)
	_label.visible = on_screen
	if on_screen:
		_label.pivot_offset = _label.size * 0.5
		_label.position = camera.unproject_position(global_position) - _label.size * 0.5


func _make_label() -> void:
	_layer = CanvasLayer.new()
	_layer.name = "TellLayer"
	_layer.layer = layer
	_layer.visible = false
	add_child(_layer)
	var settings := LabelSettings.new()
	settings.font_size = font_size
	settings.font_color = color
	settings.outline_size = outline_size
	settings.outline_color = Color.BLACK
	_label = Label.new()
	_label.text = text
	_label.label_settings = settings
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_label)


func _exit_tree() -> void:
	stop()
