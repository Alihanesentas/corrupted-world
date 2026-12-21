## Collision-free, batched edge markings visible only with the game's ASCII pass.
extends Node3D

const Art := preload("res://world/regions/recycle_bin/recycle_art.gd")
const RAMP := Color("a2ffb8")
const EDGE := Color("a2bac9")
const FLOOR := Color("61777f")
const TRIM := Color("efb56e")
const MAST := Color("bcbcbc")

@onready var _post := get_node_or_null(^"../../../../AsciiPost") as MeshInstance3D
@onready var _walls: Node3D = $"../Geometry/Walls"
@onready var _platforms: Node3D = $"../Geometry/Platforms"
@onready var _lock: ShardLock = $"../Interactions/CorridorExitDoor/Lock"
var _lines: Array[Transform3D] = []
var _door_mark: MeshInstance3D


func _ready() -> void:
	_gray_masts()
	_ramp()
	_batch("Ramp", RAMP)
	_walkways()
	_batch("Walkways", EDGE)
	_obstacles()
	_batch("Obstacles", TRIM)
	_floor_edges()
	_batch("FloorEdges", FLOOR)
	_exit()
	if _post:
		_post.visibility_changed.connect(_sync)
	_sync()


func _sync() -> void:
	visible = _post != null and _post.is_visible_in_tree()


func _gray_masts() -> void:
	for mast in $"../Dress/Relays".get_children():
		# Replace only the style reference on this instance, never the Network resource.
		var body_tag := mast.get_node(^"Body/AsciiTag") as AsciiTag
		var style := AsciiStyle.new()
		style.glyph_set = 9
		style.colour = MAST
		style.colour_mix = 1.0
		style.depth_fade = 0.15
		style.brightness = 1.35
		style.bold = 0.5
		body_tag.style = style
		Art.tag(mast.get_node(^"Glow"), 10, Color("dedede"), 1.0)


func _line(at: Vector3, size: Vector3, relative: Transform3D = Transform3D.IDENTITY) -> void:
	_lines.append(relative * Transform3D(Basis.from_scale(size), at))


func _batch(title: String, color: Color) -> void:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = BoxMesh.new()
	batch.instance_count = _lines.size()
	for i in _lines.size():
		batch.set_instance_transform(i, _lines[i])
	var draw := MultiMeshInstance3D.new()
	draw.name = title
	draw.multimesh = batch
	draw.material_override = Art.paint(color, 0.95)
	draw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Art.tag(draw, 10, color, 0.85)
	add_child(draw)
	_lines.clear()


func _ramp() -> void:
	var ramp: CSGBox3D = $"../Geometry/Ramps/RampNE"
	var half := ramp.size * 0.5
	for side in [-1.0, 1.0]:
		_line(Vector3(side * (half.x - 0.13), half.y + 0.025, 0),
			Vector3(0.21, 0.045, ramp.size.z), ramp.transform)
	for i in range(-2, 3):
		var width := 2.75 if absi(i) == 2 else 1.5
		_line(Vector3(0, half.y + 0.03, i * (half.z - 0.17) * 0.5),
			Vector3(width, 0.05, 0.17), ramp.transform)


func _walkways() -> void:
	for rail in _platforms.get_children():
		if not rail.name.contains("Rail"):
			continue
		var size: Vector3 = rail.size
		_line(rail.position + Vector3.UP * 0.58,
			Vector3(maxf(0.19, size.x), 0.13, maxf(0.19, size.z)))
		for side in [-1, 1]:
			var tip := Vector3(maxf(0, size.x - 0.2), 0, maxf(0, size.z - 0.2)) * 0.5
			_line(rail.position + tip * side, Vector3(0.19, 1.06, 0.19))
	# Leave the east ramp landing open.
	_line(Vector3(-7, 2.93, -4.94), Vector3(6, 0.16, 0.14))
	_line(Vector3(4.5, 2.93, -4.94), Vector3(5, 0.16, 0.14))
	for z in [-9.81, -6.83]:
		_line(Vector3(-1, 3.03, z), Vector3(6.2, 0.055, 0.15))
	for x in [-4, 2]:
		_line(Vector3(x, 3.03, -8.3), Vector3(0.14, 0.05, 3.05))


func _obstacles() -> void:
	for path in [^"ShelfA", ^"ShelfB", ^"ShelfC", ^"ServerBox1", ^"ServerBox2"]:
		var obstacle := _walls.get_node(path) as CSGBox3D
		var half := obstacle.size * 0.5
		var top := half.y + (0.12 if half.y > 0.8 else 0.06)
		for side in [-1, 1]:
			_line(Vector3(0, top, side * half.z), Vector3(half.x * 2, 0.08, 0.14), obstacle.transform)
			_line(Vector3(side * half.x, top, 0), Vector3(0.14, 0.08, half.z * 2), obstacle.transform)
			for end in [-1, 1]:
				_line(Vector3(side * half.x, 0, end * half.z),
					Vector3(0.12, top * 2, 0.12), obstacle.transform)


func _floor_edges() -> void:
	# Room perimeter, split at the entrance and exit.
	for z in [-9.87, 9.87]:
		_line(Vector3(0, 0.024, z), Vector3(19.8, 0.04, 0.13))
	_line(Vector3(-9.87, 0.024, -7.5), Vector3(0.13, 0.04, 5))
	_line(Vector3(-9.87, 0.024, 4), Vector3(0.13, 0.04, 12))
	_line(Vector3(9.87, 0.024, -3.5), Vector3(0.13, 0.04, 13))
	_line(Vector3(9.87, 0.024, 7.5), Vector3(0.13, 0.04, 5))
	for z in [2.65, 5.35]:
		_line(Vector3(15.5, 0.02, z), Vector3(10, 0.04, 0.14))
	_line(Vector3(-19.86, 0.02, -7.72), Vector3(0.14, 0.04, 11.55))
	_line(Vector3(-17.15, 0.02, -9.2), Vector3(0.14, 0.04, 8.6))
	_line(Vector3(-13.58, 0.02, -4.86), Vector3(7.15, 0.04, 0.14))
	_line(Vector3(-14.91, 0.02, -2.14), Vector3(9.9, 0.04, 0.14))
	_line(Vector3(-10, 0.025, -3.5), Vector3(0.17, 0.04, 2.85))


func _exit() -> void:
	for z in [2.91, 5.09]:
		_line(Vector3(9.89, 1.31, z), Vector3(0.17, 2.62, 0.2))
	_line(Vector3(9.89, 2.66, 4), Vector3(0.17, 0.2, 2.4))
	_line(Vector3(9.87, 0.04, 4), Vector3(0.25, 0.07, 2.1))
	_batch("ExitFrame", EDGE)
	_door_mark = Art.box(self, Vector3(0.43, 0.1, 2.35), Vector3(10.1, 3.13, 4), TRIM)
	_lock.unlocked.connect(_mark_unlocked)
	if _lock.is_unlocked():
		_mark_unlocked()


func _mark_unlocked() -> void:
	_door_mark.material_override = Art.paint(Art.MINT, 1.4)
