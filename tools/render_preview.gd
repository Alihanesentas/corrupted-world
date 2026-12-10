extends SceneTree
## Renders a character scene in a few animation poses to a PNG and prints the
## model height, to check looks and scale against docs/level-metrics.md.
## Opens a window briefly. Run from the repo root:
##   "$GODOT" --path . --script tools/render_preview.gd -- <res://scene.tscn> <out.png> <Anim1,Anim2,...>

const SPACING := 2.4
var frames := 0
var out_path := ""
var first_instance: Node3D


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	out_path = args[1]
	var root := Node3D.new()
	get_root().add_child(root)
	_add_lighting(root)
	var anims: PackedStringArray = args[2].split(",")
	var x := -(anims.size() - 1) * SPACING / 2.0
	for anim in anims:
		var inst: Node3D = load(args[0]).instantiate()
		inst.position.x = x
		inst.rotation_degrees.y = 25
		root.add_child(inst)
		if first_instance == null:
			first_instance = inst
		var player := inst.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if player and player.has_animation(anim):
			player.play(anim)
			player.seek(0.35 if "Attack" in anim else 0.15, true)
			player.pause()
		x += SPACING
	var cam := Camera3D.new()
	cam.position = Vector3(0, 1.0, 6.0)
	cam.fov = 45
	root.add_child(cam)
	cam.current = true


func _add_lighting(root: Node3D) -> void:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("#0B1F12")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.55, 0.55, 0.55)
	env.environment.glow_enabled = true
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 30, 0)
	root.add_child(sun)


func _process(_delta: float) -> bool:
	frames += 1
	if frames == 3:
		print("model height: %.2f m (mesh box), %.2f m (highest bone)" % [
				_body_height(first_instance), _bone_height(first_instance)])
	if frames == 10:
		get_root().get_texture().get_image().save_png(out_path)
		print("saved ", out_path)
		return true
	return false


## Height of the model itself. Parts the wrapper scene attaches through its own
## BoneAttachment3D nodes (katana, crest) are ignored.
func _body_height(inst: Node3D) -> float:
	var box := AABB()
	var first := true
	for mesh: MeshInstance3D in inst.find_children("*", "MeshInstance3D", true, false):
		if not mesh.is_visible_in_tree() or _is_wrapper_attachment(mesh, inst):
			continue
		var b := mesh.global_transform * mesh.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box.size.y


## Height of the highest bone above the model's origin. The mesh box is wrong for
## models whose armature is scaled (e.g. 0.01) and skinned back to full size.
func _bone_height(inst: Node3D) -> float:
	var top := 0.0
	for skel: Skeleton3D in inst.find_children("*", "Skeleton3D", true, false):
		for i in skel.get_bone_count():
			var y := (skel.global_transform * skel.get_bone_global_pose(i)).origin.y
			top = maxf(top, y - inst.global_position.y)
	return top


func _is_wrapper_attachment(node: Node, inst: Node3D) -> bool:
	var n := node.get_parent()
	while n != null and n != inst:
		if n is BoneAttachment3D and n.get_parent() == inst:
			return true
		n = n.get_parent()
	return false
