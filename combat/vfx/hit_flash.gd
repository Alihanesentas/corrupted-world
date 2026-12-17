class_name HitFlash
extends RefCounted
## Makes a hit read on the body itself: every mesh under a model glows a colour for a
## moment (material overlay) and the model squashes and springs back. Static helpers,
## called once per hit by CombatChaos; the tweens run on the model, in real time.

const OVERLAY_META := &"hit_flash_overlay"
const SCALE_META := &"hit_flash_scale"


## Glows `model` with `color` and fades it out over `seconds`.
static func flash(model: Node3D, color: Color, seconds: float) -> void:
	if model == null or not model.is_inside_tree():
		return
	var material := _overlay(model)
	material.albedo_color = color
	var tween := model.create_tween().set_ignore_time_scale()
	tween.tween_property(material, "albedo_color:a", 0.0, seconds).from(color.a)


## Squashes `model` flat along the hit (wider, lower) and lets it spring back.
static func squash(model: Node3D, amount: float, seconds: float) -> void:
	if model == null or not model.is_inside_tree():
		return
	if not model.has_meta(SCALE_META):
		model.set_meta(SCALE_META, model.scale)
	var home: Vector3 = model.get_meta(SCALE_META)
	var squashed := home * Vector3(1.0 + amount, 1.0 - amount, 1.0 + amount)
	var tween := model.create_tween().set_ignore_time_scale()
	tween.tween_property(model, "scale", squashed, seconds * 0.25)
	tween.tween_property(model, "scale", home, seconds * 0.75) \
		.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


## One shared overlay material per model, put on all its meshes the first time.
static func _overlay(model: Node3D) -> StandardMaterial3D:
	if model.has_meta(OVERLAY_META):
		return model.get_meta(OVERLAY_META)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.albedo_color = Color(1, 1, 1, 0)
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		mesh.material_overlay = material
	model.set_meta(OVERLAY_META, material)
	return material
