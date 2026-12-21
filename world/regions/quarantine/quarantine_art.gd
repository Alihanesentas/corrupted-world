## Local materials, ASCII styles and reusable geometry for the isolation room.
extends RefCounted

const INK := Color("101922")
const STEEL := Color("455463")
const WHITE := Color("e4f0ff")
const GOLD := Color("ffbd28")
const RED := Color("ff3347")
const MINT := Color("51ffb0")
const CYAN := Color("49dfff")
const FONT := preload("res://assets/fonts/JetBrainsMono-Regular.ttf")


static func paint(tint: Color, energy: float = 0.7) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.emission_enabled = true
	mat.emission = tint
	mat.emission_energy_multiplier = energy
	mat.roughness = 0.8
	return mat


static func tag(parent: Node, tint: Color, glyph: int = 10, mix: float = 0.78) -> void:
	var style := AsciiStyle.new()
	style.glyph_set = glyph
	style.colour = tint
	style.colour_mix = mix
	style.brightness = 1.45
	style.bold = 0.65
	style.depth_fade = 0.1
	var marker := AsciiTag.new()
	marker.name = "AsciiTag"
	marker.style = style
	parent.add_child(marker)


static func box(parent: Node3D, at: Vector3, size: Vector3, tint: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var part := MeshInstance3D.new()
	part.position = at
	part.mesh = mesh
	part.material_override = paint(tint)
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return part


static func batch(parent: Node3D, title: String, poses: Array[Transform3D], tint: Color) -> MultiMeshInstance3D:
	var mesh := MultiMesh.new()
	mesh.transform_format = MultiMesh.TRANSFORM_3D
	mesh.mesh = BoxMesh.new()
	mesh.instance_count = poses.size()
	for i in poses.size():
		mesh.set_instance_transform(i, poses[i])
	var part := MultiMeshInstance3D.new()
	part.name = title
	part.multimesh = mesh
	part.material_override = paint(tint)
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tag(part, tint)
	parent.add_child(part)
	return part


static func sign_text(parent: Node3D, at: Vector3, title: String, height: float, tint: Color) -> Label3D:
	var sign := Label3D.new()
	sign.font = FONT
	sign.font_size = 64
	sign.pixel_size = height / 64.0
	sign.outline_size = 10
	sign.modulate = tint
	sign.text = title
	sign.position = at
	parent.add_child(sign)
	return sign


static func document(kind: int) -> Node3D:
	var doc := Node3D.new()
	var colors: Array[Color] = [WHITE, CYAN, GOLD, Color("baa4ff"), Color("ff9b68")]
	var tint: Color = colors[kind]
	tag(doc, tint, 14, 0.34)
	match kind:
		0: # Report with a bent tab
			box(doc, Vector3.ZERO, Vector3(0.65, 0.89, 0.08), tint)
			box(doc, Vector3(0.22, 0.34, 0.06), Vector3(0.2, 0.2, 0.04), STEEL).rotation.z = 0.15
			for i in 3:
				box(doc, Vector3(-0.03, 0.11 - i * 0.16, 0.06), Vector3(0.43, 0.065, 0.04), INK)
		1: # Framed landscape
			box(doc, Vector3.ZERO, Vector3(1.03, 0.75, 0.1), tint)
			box(doc, Vector3(0, 0, 0.06), Vector3(0.88, 0.6, 0.05), INK)
			box(doc, Vector3(-0.17, -0.14, 0.1), Vector3(0.38, 0.38, 0.06), tint).rotation.z = PI / 4
			box(doc, Vector3(0.23, 0.11, 0.1), Vector3(0.17, 0.17, 0.06), WHITE)
		2: # Zip archive
			for i in 3:
				box(doc, Vector3(0, 0.24 * (i - 1), 0), Vector3(0.85, 0.2, 0.45), tint)
			box(doc, Vector3(0, 0, 0.24), Vector3(0.22, 0.71, 0.06), INK)
			for i in 5:
				box(doc, Vector3(0.035 if i % 2 else -0.035, 0.24 - 0.12 * i, 0.29), Vector3(0.11, 0.07, 0.05), WHITE)
		3: # Chip and pins
			box(doc, Vector3.ZERO, Vector3(0.71, 0.71, 0.18), tint)
			box(doc, Vector3(0, 0, 0.1), Vector3(0.45, 0.45, 0.06), INK)
			for i in 4:
				box(doc, Vector3(0, 0.19 * (i - 1.5), 0), Vector3(1.02, 0.08, 0.1), GOLD)
		4: # Terminal prompt
			box(doc, Vector3.ZERO, Vector3(1.02, 0.66, 0.21), INK)
			box(doc, Vector3(0, 0.28, 0.12), Vector3(1.02, 0.11, 0.06), tint)
			for side in [-1, 1]:
				box(doc, Vector3(-0.22, 0.08 * side - 0.04, 0.14), Vector3(0.28, 0.085, 0.05), tint).rotation.z = -side * 0.65
			box(doc, Vector3(0.19, -0.17, 0.14), Vector3(0.32, 0.08, 0.05), WHITE)
	return doc
