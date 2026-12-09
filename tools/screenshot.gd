extends SceneTree
## Saves a screenshot of a scene. If the scene has a node named "AsciiRect",
## its shader "blend" is set to the given value. Opens a window briefly.
##   "$GODOT" --path . --script tools/screenshot.gd -- <res://scene.tscn> <out.png> [blend] [tint_saturation]

var frames := 0
var out_path := ""


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	out_path = args[1]
	var scene: Node = load(args[0]).instantiate()
	get_root().add_child(scene)
	var rect := scene.find_child("AsciiRect", true, false) as ColorRect
	if rect and args.size() > 2:
		(rect.material as ShaderMaterial).set_shader_parameter("blend", float(args[2]))
	if rect and args.size() > 3:
		(rect.material as ShaderMaterial).set_shader_parameter("tint_saturation", float(args[3]))


func _process(_delta: float) -> bool:
	frames += 1
	if frames == 12:
		get_root().get_texture().get_image().save_png(out_path)
		print("saved ", out_path)
		return true
	return false
