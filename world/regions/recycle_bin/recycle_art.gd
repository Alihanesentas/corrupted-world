## Room-local meshes and ASCII styles. No shared materials are edited.
extends RefCounted

const PAPER := Color("fff0cb")
const GOLD := Color("ffbd43")
const BLUE := Color("64c8ff")
const INK := Color("172430")
const MINT := Color("73ffc1")


static func tag(parent: Node, glyph: int, tint: Color, strength: float, outline := false) -> void:
	var style := AsciiStyle.new()
	style.glyph_set = glyph
	style.colour = tint
	style.colour_mix = strength
	style.brightness = 1.4
	style.depth_fade = 0.12
	style.bold = 0.6
	style.outline = outline
	style.gap = outline
	var label := AsciiTag.new()
	label.name = "AsciiTag"
	label.style = style
	parent.add_child(label)


static func paint(color: Color, energy: float = 0.7) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.75
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = energy
	return mat


static func box(parent: Node3D, size: Vector3, at: Vector3, color: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.material_override = paint(color)
	parent.add_child(part)
	return part


static func document(kind: int) -> Node3D:
	var paper := Node3D.new()
	paper.name = "Paper"
	var colors: Array[Color] = [PAPER, GOLD, BLUE]
	tag(paper, 14, colors[kind], 0.5, true)
	match kind:
		0:
			box(paper, Vector3(0.74, 0.055, 0.97), Vector3.ZERO, PAPER)
			box(paper, Vector3(0.46, 0.016, 0.12), Vector3(-0.04, 0.031, -0.24), INK)
			for i in 3:
				box(paper, Vector3(0.5 - i * 0.08, 0.015, 0.04),
					Vector3(-0.02 - i * 0.04, 0.031, -0.04 + i * 0.13), Color("526773"))
			box(paper, Vector3(0.19, 0.05, 0.21), Vector3(0.28, 0.07, 0.39), PAPER).rotation.x = 0.55
		1:
			for i in 3:
				box(paper, Vector3(0.86, 0.075, 0.8), Vector3(0, i * 0.08, 0),
					GOLD if i != 1 else PAPER).rotation.y = (i - 1) * 0.16
			box(paper, Vector3(0.18, 0.25, 0.96), Vector3(0, 0.08, 0), Color("884121"))
		2:
			box(paper, Vector3(1.08, 0.07, 0.67), Vector3.ZERO, BLUE)
			box(paper, Vector3(0.44, 0.07, 0.21), Vector3(-0.32, 0, -0.42), BLUE)
			box(paper, Vector3(0.98, 0.05, 0.7), Vector3(0, 0.06, -0.035), PAPER)
			box(paper, Vector3(1.09, 0.06, 0.59), Vector3(0, 0.14, 0.04), BLUE).rotation.x = 0.16
			box(paper, Vector3(0.48, 0.03, 0.13), Vector3(-0.17, 0.2, -0.04), INK)
	return paper


static func key() -> Node3D:
	var model := Node3D.new()
	model.name = "ExitKey"
	tag(model, 14, GOLD, 0.85, true)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.14
	ring.outer_radius = 0.31
	ring.rings = 16
	ring.ring_segments = 8
	var bow := MeshInstance3D.new()
	bow.mesh = ring
	bow.position.x = -0.42
	bow.material_override = paint(GOLD, 1.3)
	model.add_child(bow)
	box(model, Vector3(0.92, 0.14, 0.16), Vector3(0.26, 0, 0), GOLD)
	for i in 2:
		box(model, Vector3(0.13, 0.14, 0.25), Vector3(0.38 + 0.25 * i, 0, 0.15), GOLD)
	return model
