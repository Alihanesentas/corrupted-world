extends MeshInstance3D
## Full-screen ASCII pass. The toggle_ascii action (F2) shows or hides it in any scene.


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_ascii"):
		visible = not visible
