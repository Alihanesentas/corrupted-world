@tool
class_name HubTechProps
extends Node3D
## The Hub's wall props drawn as computer parts (y 23 Dec 2026): Rack* are server racks (slot
## fronts with dark gaps, vent slits, LEDs blinking in turn), Rib* heat sinks (bright fins over a
## dark base, copper heat pipes), Patch* circuit boards (copper traces, chips, LED), Junk* IC
## packages and capacitors. Dark bodies, bright details, so each reads in the ASCII view too.
## The CSG boxes in hub.tscn stay the solid parts (walk map and collision); this only draws.
## Built at load time, never saved. The LED signal posts are HubLedPosts.

const META := &"hub_tech"
## LED groups that light in turn on the racks.
const LED_GROUPS := 3

## The CSG props, from this node.
@export var walls_path: NodePath = ^"../Geometry/Walls"
@export var racks: PackedStringArray = ["Rack1", "Rack2", "Rack3", "Rack4"]
@export var heatsinks: PackedStringArray = ["Rib1", "Rib2", "Rib3", "Rib4", "Rib5", "Rib6", "Rib7", "Rib8"]
## Patch5 is gone (it stood in the west exit, y 23 Dec 2026).
@export var boards: PackedStringArray = ["Patch1", "Patch2", "Patch3", "Patch4"]
@export var chips: PackedStringArray = ["Junk1", "Junk3", "Junk5"]
@export var capacitors: PackedStringArray = ["Junk2", "Junk4", "Junk6"]
## Seconds for the rack LEDs to light every group once.
@export var blink_period: float = 1.2

@export_group("Materials")
@export var dark_material: Material = preload("res://world/props/materials/hub/hub_rack.tres")
@export var blade_material: Material = preload("res://world/props/materials/hub/hub_rack_blade.tres")
@export var metal_material: Material = preload("res://world/props/materials/hub/hub_heatsink.tres")
@export var copper_material: Material = preload("res://world/props/materials/hub/hub_copper.tres")
@export var ic_material: Material = preload("res://world/props/materials/hub/hub_ic.tres")
@export var capacitor_material: Material = preload("res://world/props/materials/hub/hub_capacitor.tres")
@export var led_cyan_material: Material = preload("res://world/props/materials/hub/hub_led_cyan.tres")
@export var led_green_material: Material = preload("res://world/props/materials/hub/hub_led_green.tres")

## Props built, by kind (the test reads it).
var counts: Dictionary = {}
## Every MultiMeshInstance3D built, so the test can check each material has an ASCII style.
var parts: Array[MultiMeshInstance3D] = []

## Part kind → [cylinder?, material, transforms]. One MultiMesh per kind.
var _groups: Dictionary = {}
var _leds: Array[MultiMeshInstance3D] = []
var _time: float = 0.0


func _ready() -> void:
	for child in get_children(true):
		if child.has_meta(META):
			child.queue_free()
	var walls := get_node_or_null(walls_path)
	if walls == null:
		return
	for id in racks:
		_rack(walls.get_node(id) as CSGBox3D)
	for id in heatsinks:
		_heatsink(walls.get_node(id) as CSGBox3D)
	for id in boards:
		_board(walls.get_node(id) as CSGBox3D)
	for id in chips:
		_chip(walls.get_node(id) as CSGBox3D)
	for id in capacitors:
		_capacitor(walls.get_node(id) as CSGBox3D)
	_build()


func _process(delta: float) -> void:
	_time += delta
	var lit := int(fmod(_time, blink_period) / blink_period * LED_GROUPS)
	for instance in _leds:
		instance.visible = instance.get_meta(&"led_group") == lit


## Six slot fronts with dark gaps between them, vent slits on the left, three LEDs on the right.
func _rack(box: CSGBox3D) -> void:
	var xf := _local(box)
	var s := _inward(xf)
	var front := s * (box.size.z * 0.5 + 0.01)
	var half := box.size.x * 0.5
	for i in 6:
		var y := -0.95 + 0.38 * i
		_put(&"blade", false, blade_material, xf, Vector3(0.0, y, front), Vector3(box.size.x - 0.12, 0.26, 0.02))
		for v in 4:
			_put(&"vent", false, dark_material, xf, Vector3(-half + 0.14 + 0.1 * v, y, front + s * 0.012),
				Vector3(0.05, 0.18, 0.01))
		for led in 3:
			var material := led_green_material if led == 1 else led_cyan_material
			# Kind "led<group>_<colour>": the group lights in turn, one MultiMesh per colour.
			var kind := StringName("led%d_%d" % [(i + led) % LED_GROUPS, 1 if led == 1 else 0])
			_put(kind, false, material, xf, Vector3(half - 0.12 - 0.12 * led, y, front + s * 0.014), Vector3(0.08, 0.07, 0.02))
	_count(&"racks")


## Upright fins standing out from the dark rib with dark gaps between them (a comb seen from the
## front and from above, never a slab), crossed by three copper heat pipes.
func _heatsink(box: CSGBox3D) -> void:
	var xf := _local(box)
	var s := _inward(xf)
	var height := box.size.y - 0.15
	var depth := box.size.z + 0.1
	for i in 4:
		var x := (i - 1.5) * 0.24
		_put(&"fin", false, metal_material, xf, Vector3(x, -0.05, s * 0.05), Vector3(0.05, height, depth))
	var pipe_z := s * (box.size.z * 0.5 + 0.14)
	for y in [-0.9, 0.1, 1.1]:
		_put(&"pipe", false, copper_material, xf, Vector3(0.0, y, pipe_z), Vector3(0.84, 0.08, 0.08))
	_count(&"heatsinks")


## Copper traces, two chips and a status LED on the board's front.
func _board(box: CSGBox3D) -> void:
	var xf := _local(box)
	var s := _inward(xf)
	var z := s * (box.size.z * 0.5 + 0.008)
	var rows := [[1.1, 0.0], [0.7, -0.2], [0.95, 0.08], [0.6, 0.25]]
	for i in rows.size():
		_put(&"trace", false, copper_material, xf, Vector3(rows[i][1], -0.32 + 0.21 * i, z), Vector3(rows[i][0], 0.045, 0.01))
	for col in [[-0.45, 0.6], [0.1, 0.45], [0.42, 0.7]]:
		_put(&"trace", false, copper_material, xf, Vector3(col[0], 0.0, z), Vector3(0.045, col[1], 0.01))
	_put(&"board_ic", false, ic_material, xf, Vector3(-0.15, 0.1, z + s * 0.02), Vector3(0.28, 0.2, 0.04))
	_put(&"board_ic", false, ic_material, xf, Vector3(0.32, -0.18, z + s * 0.02), Vector3(0.22, 0.22, 0.04))
	_put(&"board_led", false, led_green_material, xf, Vector3(0.5, 0.3, z + s * 0.01), Vector3(0.08, 0.08, 0.02))
	_count(&"boards")


## An IC package: silver legs down both long sides, a metal lid and a pin-1 LED on top.
func _chip(box: CSGBox3D) -> void:
	var xf := _local(box)
	var size := box.size
	var along_x := size.x >= size.z
	var length := size.x if along_x else size.z
	var width := size.z if along_x else size.x
	var legs := int((length - 0.2) / 0.2)
	var y := -size.y * 0.5 + 0.08
	for i in legs:
		var t := (i - (legs - 1) * 0.5) * 0.2
		for side in [-1.0, 1.0]:
			var off: float = side * (width * 0.5 + 0.05)
			var at := Vector3(t, y, off) if along_x else Vector3(off, y, t)
			var leg := Vector3(0.09, 0.16, 0.12) if along_x else Vector3(0.12, 0.16, 0.09)
			_put(&"leg", false, metal_material, xf, at, leg)
	var top := size.y * 0.5 + 0.006
	_put(&"lid", false, metal_material, xf, Vector3(0.0, top, 0.0), Vector3(size.x * 0.5, 0.012, size.z * 0.5))
	_put(&"pin1", false, led_cyan_material, xf, Vector3(size.x * 0.36, top, size.z * 0.36), Vector3(0.1, 0.02, 0.1))
	_count(&"chips")


## A round capacitor wrapped around the box: sleeve, metal top with a dark vent cross, polarity stripe.
func _capacitor(box: CSGBox3D) -> void:
	var xf := _local(box)
	var r := Vector2(box.size.x, box.size.z).length() * 0.5 + 0.03
	var h := box.size.y + 0.04
	var base := Vector3(xf.origin.x, xf.origin.y - box.size.y * 0.5, xf.origin.z)
	var upright := Transform3D(Basis(), base)
	_put(&"sleeve", true, capacitor_material, upright, Vector3(0.0, h * 0.5, 0.0), Vector3(r * 2.0, h, r * 2.0))
	_put(&"cap_top", true, metal_material, upright, Vector3(0.0, h + 0.01, 0.0), Vector3(r * 1.92, 0.03, r * 1.92))
	_put(&"cross", false, dark_material, upright, Vector3(0.0, h + 0.03, 0.0), Vector3(r * 1.6, 0.012, 0.09))
	_put(&"cross", false, dark_material, upright, Vector3(0.0, h + 0.03, 0.0), Vector3(0.09, 0.012, r * 1.6))
	var dir := Vector3(-base.x, 0.0, -base.z).normalized()
	var facing := Transform3D(Basis(Vector3.UP.cross(dir), Vector3.UP, dir), base)
	_put(&"stripe", false, metal_material, facing, Vector3(0.0, h * 0.5, r - 0.01), Vector3(0.2, h * 0.85, 0.03))
	_count(&"capacitors")


## One MultiMesh per part kind; the rack LED groups blink in turn.
func _build() -> void:
	var box := BoxMesh.new()
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = 0.5
	cylinder.bottom_radius = 0.5
	cylinder.height = 1.0
	cylinder.radial_segments = 16
	for kind: StringName in _groups:
		var group: Array = _groups[kind]
		var instance := _multi(cylinder if group[0] else box, group[1], group[2])
		parts.append(instance)
		_add(instance)
		if String(kind).begins_with("led"):
			instance.set_meta(&"led_group", String(kind).substr(3, 1).to_int())
			_leds.append(instance)


func _put(kind: StringName, is_round: bool, material: Material, xf: Transform3D, at: Vector3, size: Vector3) -> void:
	if not _groups.has(kind):
		_groups[kind] = [is_round, material, []]
	_groups[kind][2].append(Transform3D(xf.basis * Basis.from_scale(size), xf * at))


## The prop's transform in this node's space.
func _local(node: Node3D) -> Transform3D:
	return global_transform.affine_inverse() * node.global_transform


## +1 or -1: which way the prop's local Z faces the Hub's centre.
func _inward(xf: Transform3D) -> float:
	return 1.0 if xf.basis.z.dot(-xf.origin) > 0.0 else -1.0


func _count(kind: StringName) -> void:
	counts[kind] = int(counts.get(kind, 0)) + 1


func _multi(mesh: Mesh, material: Material, xforms: Array) -> MultiMeshInstance3D:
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


func _add(node: Node) -> void:
	node.set_meta(META, true)
	add_child(node, false, Node.INTERNAL_MODE_FRONT)
