extends Node3D
## Shows every character model side by side, each playing its idle loop.
## The interact action toggles the ASCII overlay to compare both looks.

@onready var _models: Node3D = $Models
@onready var _overlay: CanvasLayer = $AsciiOverlay


func _ready() -> void:
	for model in _models.get_children():
		var anim_player := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if anim_player == null:
			continue
		var idle: StringName = _find_idle(anim_player)
		if idle != &"":
			anim_player.play(idle)


## Prefers an animation named exactly "Idle", else the first one ending in "Idle".
func _find_idle(anim_player: AnimationPlayer) -> StringName:
	if anim_player.has_animation(&"Idle"):
		return &"Idle"
	for anim_name in anim_player.get_animation_list():
		if String(anim_name).ends_with("Idle"):
			return anim_name
	return &""


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact"):
		_overlay.visible = not _overlay.visible
