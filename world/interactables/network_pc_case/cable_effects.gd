extends Node3D
## Flexible leads, damaged plugs and local fault indicators.

enum Kind { POWER, DATA, GPU }
@export var kind: Kind
@export var insertion_time: float = 0.4
@export var highlight_energy: float = 4.0
@export var fault_energy: float = 3.0
@export var roof_height: float = 2.6
@export var lamp_diameter: float = 0.54
@export var spark_count: int = 96
@export var smoke_count: int = 48

const FaultSign := preload("res://world/interactables/network_pc_case/fault_sign.gd")
var fault_sign := FaultSign.new()
const FaultOverlay := preload("res://world/interactables/network_pc_case/fault_overlay.gd")
var overlay := FaultOverlay.new()
var visual: GeometryInstance3D
var ascii_post: Node3D
var unobstructed: bool = false

const SOCKET := Vector3(0, 1.13, 0.39)
const STEPS := 9
var plug := Node3D.new()
var beacon := OmniLight3D.new()
var indicator := StandardMaterial3D.new()
var wires: Array[MeshInstance3D] = []
var particles: CPUParticles3D
var faulty: bool = true
var next: bool = false
var elapsed: float = 0.0


func _ready() -> void:
	add_child(plug)
	add_child(beacon)
	beacon.position = Vector3(0, roof_height + 0.55, -0.12)
	beacon.light_color = [Color("fff89d"), Color("ff0810"), Color("dbac8b")][kind]
	beacon.light_cull_mask = 512
	beacon.omni_range = 1.45
	beacon.light_energy = 0.0
	var dark := _material(Color("242833"))
	var metal := _material(Color("e8b769"))
	var body := _material(Color("71351c")) if kind == Kind.GPU else dark
	_box(plug, Vector3.ZERO, Vector3(0.56, 0.15, 0.17), body)
	var rows := 2 if kind == Kind.POWER else 1
	var pins := 12 if kind == Kind.POWER else 6
	for row in rows:
		for pin in pins:
			var x := ((pin + 0.5) / pins - 0.5) * 0.5
			_box(plug, Vector3(x, row * 0.06 - 0.03, 0.09), Vector3(0.028, 0.035, 0.03), metal)
	var colors: Array[Color] = [Color("f3b337"), Color("242736"), Color("df7231"), Color("242736")]
	if kind == Kind.DATA:
		colors = [Color("ec242a")]
	elif kind == Kind.GPU:
		colors = [Color("35303b"), Color("c77d25"), Color("251f27")]
	for color in colors:
		var mat := _material(color)
		for i in STEPS:
			wires.append(_box(self, Vector3.ZERO, Vector3.ONE, mat))
	indicator.emission_enabled = true
	indicator.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var base := Vector3(0, roof_height, -0.22)
	_box(self, base + Vector3.UP * 0.04, Vector3(0.64, 0.08, 0.6), dark)
	if kind == Kind.DATA:
		var lens := SphereMesh.new()
		lens.radius = lamp_diameter * 0.5
		lens.height = lamp_diameter
		lens.material = indicator
		var lamp := MeshInstance3D.new()
		lamp.mesh = lens
		lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		lamp.position = base + Vector3.UP * 0.2
		add_child(lamp)
		visual = lamp
	else:
		_box(self, base + Vector3.UP * 0.09, Vector3(0.46, 0.04, 0.34), indicator)
		_make_particles(kind == Kind.POWER)
		visual = particles
	fault_sign.kind = kind
	var signs := CanvasLayer.new()
	signs.layer = 12
	add_child(signs)
	overlay.kind = kind
	signs.add_child(overlay)
	signs.add_child(fault_sign)
	# Project after the camera rig has moved.
	process_priority = 100
	_bind_view.call_deferred()
	_draw_lead(0.0)


func _bind_view() -> void:
	var scene := get_tree().current_scene
	if scene:
		ascii_post = scene.get_node_or_null("AsciiPost") as Node3D
	if ascii_post:
		ascii_post.visibility_changed.connect(_sync_view)
	_sync_view()


func _sync_view() -> void:
	var ascii_on := is_instance_valid(ascii_post) and ascii_post.is_visible_in_tree()
	visual.visible = not ascii_on and (is_processing() or kind == Kind.DATA)
	if particles:
		particles.emitting = visual.visible
	if not ascii_on:
		overlay.hide()


func _physics_process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	unobstructed = false
	if not camera or not is_visible_in_tree():
		return
	var vent := to_global(Vector3(0, roof_height + 0.12, -0.22))
	if not camera.is_position_in_frustum(vent):
		return
	# World, characters and physics props can block the vent. Ignore trigger areas.
	var origin := camera.project_ray_origin(camera.unproject_position(vent))
	var query := PhysicsRayQueryParameters3D.create(origin, vent, 1 | 2 | 4 | 8 | 256)
	unobstructed = get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	return mat


func _box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = mat
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.set_layer_mask_value(10, true)
	parent.add_child(part)
	part.position = pos
	return part


func _make_particles(sparks: bool) -> void:
	particles = CPUParticles3D.new()
	add_child(particles)
	particles.position = Vector3(0, roof_height + 0.19, -0.22)
	particles.amount = spark_count if sparks else smoke_count
	particles.lifetime = 0.52 if sparks else 1.65
	particles.preprocess = particles.lifetime
	particles.direction = Vector3.UP
	particles.spread = 15.0 if sparks else 10.0
	particles.gravity = Vector3(0, -7, 1.2) if sparks else Vector3(0, 0.35, 0.24)
	particles.initial_velocity_min = 3.6 if sparks else 0.72
	particles.initial_velocity_max = 5.4 if sparks else 1.12
	particles.explosiveness = 0.68 if sparks else 0.0
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var puff := BoxMesh.new()
	puff.size = Vector3(0.26, 0.74, 0.26) if sparks else Vector3.ONE * 0.56
	var mat := _material(Color.WHITE)
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if sparks:
		mat.emission_enabled = true
		mat.emission = Color("fff984")
		mat.emission_energy_multiplier = 8.0
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	puff.material = mat
	particles.mesh = puff
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color("fff971") if sparks else Color(0.97, 0.98, 1, 0.83),
		Color(1, 1, 0.95, 0) if sparks else Color(0.81, 0.84, 0.89, 0)])
	particles.color_ramp = fade
	particles.emitting = true


func _draw_lead(t: float) -> void:
	var anchor := Vector3(-0.37, 0.44, 0.38)
	var loose := Vector3(0.12, 0.72, 0.68)
	if kind == Kind.DATA:
		anchor = Vector3(-0.3, 1.31, 0.32)
		loose = Vector3(0.08, 0.4, 0.65)
	elif kind == Kind.GPU:
		loose = Vector3(0.15, 0.83, 0.72)
	plug.position = loose.lerp(SOCKET, t)
	plug.rotation.z = (1.0 - t) * (-0.32 if kind == Kind.DATA else 0.4)
	var last := anchor
	for i in STEPS:
		var u := float(i + 1) / STEPS
		var bend := Vector3(-0.12, -0.32, 0.24) * sin(PI * u)
		var tip := anchor.lerp(plug.position, u) + bend
		var axis := tip - last
		var side := axis.cross(Vector3.FORWARD).normalized()
		var basis3 := Basis(side, axis.normalized(), side.cross(axis.normalized()))
		var count := int(float(wires.size()) / STEPS)
		for k in count:
			var wire := wires[k * STEPS + i]
			wire.position = (tip + last) * 0.5 + side * (k - (count - 1) * 0.5) * 0.063
			wire.basis = basis3 * Basis.from_scale(Vector3(0.22 if kind == Kind.DATA else 0.062,
				axis.length() + 0.018, 0.034 if kind == Kind.DATA else 0.065))
		last = tip


func _process(delta: float) -> void:
	elapsed += delta
	var pulse := 0.75 + 0.25 * sin(elapsed * 6.0)
	var lit := kind != Kind.DATA or fmod(elapsed, 0.85) < 0.47
	if unobstructed:
		fault_sign.track(self, roof_height, next)
		if is_instance_valid(ascii_post) and ascii_post.is_visible_in_tree():
			overlay.track(self, roof_height, elapsed, lit)
	else:
		fault_sign.hide()
		overlay.hide()
	beacon.light_energy = (fault_energy + (highlight_energy * pulse if next else 0.0)) if lit else 0.0
	var color: Color = [Color("fff885"), Color("ff0000"), Color("ff9437")][kind]
	indicator.albedo_color = color if lit else Color("170002")
	indicator.emission = color
	indicator.emission_energy_multiplier = (10.0 if next else 7.0) if lit else 0.0


func connect_plug() -> void:
	set_process(false)
	set_physics_process(false)
	overlay.hide()
	fault_sign.hide()
	beacon.light_energy = 0.0
	indicator.emission_enabled = false
	indicator.albedo_color = Color("26393c")
	if particles:
		particles.emitting = false
		particles.visible = false
	var tween := create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_method(_draw_lead, 0.0, 1.0, insertion_time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await tween.finished
	faulty = false
	indicator.albedo_color = Color("47846c")
