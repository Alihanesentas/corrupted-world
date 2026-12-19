@tool
class_name HubBase
extends Node3D
## The Hub dressed as the player's base (x 19 Dec 2026: "a proper floor, walls and props", three
## styles mixed): a command post (floor tiles, cable channels to every exit, console screens),
## a server shrine (the column on its dais with a turning holo ring and blinking slots) and a
## scrap camp (a glowing core over the fire pit). Everything here only draws: the solid parts
## (dais, column, racks, consoles, pit, junk) are CSG in hub.tscn's Geometry, so the walk map
## and collision see them. Built at load time from the numbers below; MultiMeshes, no files.

## Floor radius the tiles and channels stay inside (the ring wall's inner face).
@export var floor_radius: float = 15.0
## Tile seam spacing in metres.
@export var tile_size: float = 2.0
## Radii of the glowing rings on the floor.
@export var ring_radii: PackedFloat32Array = [2.4, 4.2, 10.0]
## Where the cable channels start (out from the centre emblem) and their width.
@export var channel_start: float = 2.6
@export var channel_width: float = 0.5
## Teal of the command post's lights (rings, channels, screens, holo ring).
@export var tech_color: Color = Color(0.37, 0.75, 0.72)
## Amber of the scrap camp's core and the server slots.
@export var camp_color: Color = Color(1.0, 0.62, 0.3)
## Centre of the dais and server column (matches Geometry/Platforms/Dais in hub.tscn). Off the
## Hub's centre on purpose: the test scenes use the open middle as their arena.
@export var shrine_position: Vector3 = Vector3(8.66025, 0.0, 5.0)
## Fire pit centre (matches Geometry/Walls/FirePit in hub.tscn).
@export var pit_position: Vector3 = Vector3(-10.0, 0.0, -6.0)
## Holo ring turn speed, degrees per second.
@export var holo_speed: float = 18.0
## Console screens: angle from north (clockwise, degrees) and the text they show.
@export var screens: Dictionary = {
	140.0: "MEM  [####--] 64%\nNET  [###---] 51%\nDSK  [#####-] 88%",
	153.0: "> ps aux | grep virus\n  1337 virusd  98.9%\n> kill -9 1337_",
	166.0: "REGIONS\n MEMORY  ...\n NETWORK ...\n STORAGE ...",
}
## Radius the consoles stand on (matches Geometry/Walls/Console* in hub.tscn).
@export var console_radius: float = 13.6

var _time: float = 0.0
var _holo: Node3D
var _core: MeshInstance3D
var _fire: OmniLight3D
var _slots: MultiMeshInstance3D


func _ready() -> void:
	for child in get_children(true):
		if child.has_meta(&"hub_base"):
			child.queue_free()
	_add(_tiles())
	_add(_rings())
	_add(_channels())
	_add_shrine()
	_add_camp()
	_add_screens()


func _process(delta: float) -> void:
	_time += delta
	if _holo:
		_holo.rotation.y += deg_to_rad(holo_speed) * delta
	var flicker := 0.85 + 0.15 * sin(_time * 7.3) * sin(_time * 2.9 + 1.0)
	if _fire:
		_fire.light_energy = 2.2 * flicker
	if _core:
		_core.scale = Vector3.ONE * (0.92 + 0.08 * flicker)
	if _slots:
		_slots.visible = fmod(_time, 1.6) > 0.25


## Number of floor seams drawn (the test reads it).
func seam_count() -> int:
	return _count_tiles()


## A point on the ring at `angle` degrees clockwise from north (-Z), `r` metres out.
static func on_ring(r: float, angle: float, y: float = 0.0) -> Vector3:
	var a := deg_to_rad(angle)
	return Vector3(r * sin(a), y, -r * cos(a))


## Seams on a square grid, each cut to the floor circle.
func _tiles() -> MultiMeshInstance3D:
	var xforms: Array[Transform3D] = []
	var steps := int(floor_radius / tile_size)
	for i in range(-steps, steps + 1):
		var c := i * tile_size
		var half := sqrt(maxf(floor_radius * floor_radius - c * c, 0.0))
		if half < 0.5:
			continue
		var length := half * 2.0
		xforms.append(Transform3D(Basis().scaled(Vector3(0.05, 0.01, length)),
			Vector3(c, 0.006, 0.0)))
		xforms.append(Transform3D(Basis().scaled(Vector3(length, 0.01, 0.05)),
			Vector3(0.0, 0.006, c)))
	return _multi(BoxMesh.new(), _flat(Color(0.07, 0.075, 0.08)), xforms)


func _count_tiles() -> int:
	var n := 0
	var steps := int(floor_radius / tile_size)
	for i in range(-steps, steps + 1):
		var c := i * tile_size
		if sqrt(maxf(floor_radius * floor_radius - c * c, 0.0)) >= 0.5:
			n += 2
	return n


## Dashed glowing rings, like traces around a die.
func _rings() -> MultiMeshInstance3D:
	var xforms: Array[Transform3D] = []
	for r in ring_radii:
		var count := int(TAU * r / 0.9)
		for i in count:
			var angle := 360.0 * i / count
			var basis := Basis(Vector3.UP, -deg_to_rad(angle)).scaled(Vector3(0.55, 0.012, 0.06))
			xforms.append(Transform3D(basis, on_ring(r, angle, 0.012)))
	return _multi(BoxMesh.new(), _glow(tech_color, 1.4), xforms)


## A dark channel to each exit with a glowing cable down its middle.
func _channels() -> Node3D:
	var root := Node3D.new()
	var dark: Array[Transform3D] = []
	var lit: Array[Transform3D] = []
	var length := floor_radius - 0.5 - channel_start
	for angle in [0.0, 90.0, 180.0, 270.0]:
		var basis := Basis(Vector3.UP, -deg_to_rad(angle))
		var mid := on_ring(channel_start + length * 0.5, angle, 0.01)
		dark.append(Transform3D(basis.scaled(Vector3(channel_width, 0.014, length)), mid))
		lit.append(Transform3D(basis.scaled(Vector3(0.07, 0.02, length)), mid))
	root.add_child(_multi(BoxMesh.new(), _flat(Color(0.04, 0.045, 0.05)), dark))
	root.add_child(_multi(BoxMesh.new(), _glow(tech_color, 0.9), lit))
	return root


## The column's blinking slots, the holo ring around it and a light on top.
func _add_shrine() -> void:
	var slots: Array[Transform3D] = []
	for face in 4:
		var basis := Basis(Vector3.UP, deg_to_rad(45.0 + 90.0 * face))
		for row in 6:
			for col in 2:
				var local := Vector3(-0.25 + 0.5 * col, 0.9 + 0.42 * row, 0.66)
				slots.append(Transform3D(basis.scaled(Vector3(0.3, 0.06, 0.02)),
					shrine_position + basis * local))
	_slots = _multi(BoxMesh.new(), _glow(camp_color, 2.0), slots)
	_add(_slots)
	_holo = Node3D.new()
	_holo.position = shrine_position + Vector3(0.0, 2.7, 0.0)
	var torus := TorusMesh.new()
	torus.inner_radius = 1.45
	torus.outer_radius = 1.55
	torus.rings = 48
	var ring := MeshInstance3D.new()
	ring.mesh = torus
	ring.material_override = _glow(tech_color, 2.0)
	ring.rotation_degrees.x = 8.0
	_holo.add_child(ring)
	for i in 4:
		var label := Label3D.new()
		label.text = ["KERNEL OK", "UPTIME 0x2A", "REPAIR.EXE", "ROOT@BASE"][i]
		label.font_size = 24
		label.modulate = tech_color
		label.position = on_ring(1.5, 90.0 * i, 0.25)
		label.rotation.y = -deg_to_rad(90.0 * i) + PI
		_holo.add_child(label)
	_add(_holo)
	var top := OmniLight3D.new()
	top.position = shrine_position + Vector3(0.0, 4.3, 0.0)
	top.light_color = tech_color
	top.light_energy = 1.2
	top.omni_range = 7.0
	_add(top)


## The scrap camp's core: a glowing lump hovering over the fire pit, and its light.
func _add_camp() -> void:
	_core = MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.32
	sphere.height = 0.64
	sphere.radial_segments = 8
	sphere.rings = 4
	_core.mesh = sphere
	_core.material_override = _glow(camp_color, 3.0)
	_core.position = pit_position + Vector3(0.0, 0.85, 0.0)
	_add(_core)
	_fire = OmniLight3D.new()
	_fire.position = pit_position + Vector3(0.0, 1.2, 0.0)
	_fire.light_color = camp_color
	_fire.omni_range = 5.0
	_fire.light_energy = 2.2
	_add(_fire)


## A lit screen with ASCII readouts on each console.
func _add_screens() -> void:
	for angle: float in screens:
		var screen := Node3D.new()
		screen.position = on_ring(console_radius - 0.05, angle, 1.35)
		screen.rotation.y = -deg_to_rad(angle)
		screen.rotation.x = deg_to_rad(-15.0)
		var glass := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(1.3, 0.62)
		glass.mesh = quad
		glass.material_override = _glow(tech_color * 0.35, 0.6)
		screen.add_child(glass)
		var label := Label3D.new()
		label.text = String(screens[angle])
		label.font_size = 18
		label.pixel_size = 0.004
		label.modulate = tech_color
		label.position.z = 0.01
		screen.add_child(label)
		_add(screen)


func _add(node: Node) -> void:
	node.set_meta(&"hub_base", true)
	add_child(node, false, Node.INTERNAL_MODE_FRONT)


func _multi(mesh: Mesh, material: Material, xforms: Array[Transform3D]) -> MultiMeshInstance3D:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh
	multimesh.instance_count = xforms.size()
	for i in xforms.size():
		multimesh.set_instance_transform(i, xforms[i])
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = multimesh
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return instance


func _flat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.9
	return m


func _glow(color: Color, energy: float) -> StandardMaterial3D:
	var m := _flat(color)
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	return m
