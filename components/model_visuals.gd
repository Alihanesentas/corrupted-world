class_name ModelVisuals
extends Node
## Adapts an imported character model without editing the imported file:
## hides unused meshes, swaps the palette texture and makes locomotion
## animations loop. Runs once in _ready.

@export var model: Node3D
## Names of MeshInstance3D nodes inside the model to hide (extra weapons etc.).
@export var hidden_meshes: Array[StringName] = []
## Replaces the model's palette texture. Leave empty to keep the original.
@export var palette_texture: Texture2D
## Replaces every visible mesh's material (e.g. a value_lift shader). Wins over
## palette_texture.
@export var override_material: Material
## Animations that should loop (idle, walk, run).
@export var looping_animations: Array[StringName] = []


func _ready() -> void:
	if model == null:
		push_warning("ModelVisuals: model is not set")
		return
	_apply_meshes()
	_apply_loops()


func _apply_meshes() -> void:
	var material: Material = override_material
	if material == null and palette_texture:
		var palette := StandardMaterial3D.new()
		palette.albedo_texture = palette_texture
		material = palette
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if mesh.name in hidden_meshes:
			mesh.visible = false
		elif material:
			mesh.material_override = material


func _apply_loops() -> void:
	var player := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if player == null:
		return
	for anim_name in looping_animations:
		if player.has_animation(anim_name):
			player.get_animation(anim_name).loop_mode = Animation.LOOP_LINEAR
