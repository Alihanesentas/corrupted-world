## Coordinate Network's power sparks, data waves and GPU smoke with the three plugs.
extends Node3D

const Sparks := preload("res://world/props/network_antenna_sparks.gd")
const Waves := preload("res://world/props/network_antenna_waves.gd")
const NetworkExpert := preload("res://npcs/expert/network_expert.gd")

@export_group("Antenna leads")
@export var pillar_1: Array[PropCableMesh]
@export var pillar_2: Array[PropCableMesh]
@export var pillar_3: Array[PropCableMesh]
@export var corner_ne: Array[PropCableMesh]
@export var corner_sw: Array[PropCableMesh]

@export_group("Finish")
@export var steel := Color("b1b7bf")
@export var yellow := Color("ffda24")
@export_range(0.1, 3.0, 0.05) var pulse_seconds: float = 1.0
@export var red := Color("ff2028")
@export_range(0.1, 3.0, 0.05) var data_pulse_seconds: float = 0.75
@export var dim_energy: float = 0.28
@export var bright_energy: float = 2.2

@onready var _repair: Node = $"../../Interactions/NetworkPC/Repair"
@onready var _sparks: Sparks = $Sparks
@onready var _waves: Waves = $WaveLayer/Waves
var _pulses: Array[ShaderMaterial] = []
var _warning: Dictionary[MeshInstance3D, ShaderMaterial] = {}
var _normal: Dictionary[MeshInstance3D, Material] = {}
var _elapsed: float = 0.0
var _period: float


func _ready() -> void:
	set_process(false)
	_register($"../Masts/Pillar1", pillar_1)
	_register($"../Masts/Pillar2", pillar_2)
	_register($"../Masts/Pillar3", pillar_3)
	_register($"../Masts/PillarCornerNE", corner_ne)
	_register($"../Masts/PillarCornerSW", corner_sw)
	Events.shard_collected.connect(_on_shard)
	_repair.connect(&"cable_connected", _on_connected)
	_bind_expert.call_deferred()


func _bind_expert() -> void:
	# The expert enters the tree after the room, outside the world scene.
	for npc in get_tree().get_nodes_in_group(&"expert"):
		var expert := npc as NetworkExpert
		if expert and expert.region_id == &"network":
			expert.data_goal_changed.connect(_on_data_goal.bind(expert))
			_on_data_goal(expert)
			return


func _register(mast: SignalMast, leads: Array[PropCableMesh]) -> void:
	# Keep the world shader's camera cutout. Only these instances get new materials.
	var metal := mast.body_material.duplicate() as ShaderMaterial
	metal.set_shader_parameter(&"albedo_color", steel)
	metal.set_shader_parameter(&"roughness_value", 0.32)
	metal.set_shader_parameter(&"emission_color", steel)
	metal.set_shader_parameter(&"emission_energy", 0.23)
	var pulse := metal.duplicate() as ShaderMaterial
	_pulses.append(pulse)

	var tag: AsciiTag = mast.get_node("Body/AsciiTag")
	tag.style = tag.style.duplicate() as AsciiStyle
	tag.style.glyph_set = 9 # Metal
	tag.style.brightness = 1.15
	for holder: Node in [mast.get_node("Body"), mast.get_node("Glow")]:
		for part in holder.get_children(true):
			if part is MeshInstance3D:
				part.material_override = metal
				_normal[part as MeshInstance3D] = metal
				_warning[part as MeshInstance3D] = pulse
	# The lamp extends 30 cm above the shaft.
	var tip := mast.to_global(Vector3.UP * (mast.mast_height + 0.3))
	_sparks.add_tip(tip)
	_waves.add_tip(tip)
	for lead in leads:
		# Override the internal renderer, leaving both generated mesh surfaces intact.
		for child in lead.get_children(true):
			if child is MeshInstance3D:
				_normal[child as MeshInstance3D] = child.material_override
				_warning[child as MeshInstance3D] = pulse
		_sparks.add_lead(lead)


func _on_shard(region: StringName, count: int, _total: int, _line: String) -> void:
	if region != &"network" or count != 0 or is_processing() or _repair.get(&"done") != 0:
		return
	_start_pulses(yellow, pulse_seconds)
	_sparks.start()


func _on_data_goal(expert: NetworkExpert) -> void:
	# GPU combat shares the goal signal. Smoke leaves the steel and cable materials alone.
	if _repair.get(&"done") == 2 and expert.gpu_step == NetworkExpert.GpuStep.FIGHT:
		_sparks.start(Sparks.SMOKE)
		return
	# Hunt progress also emits this signal. Keep the original packet timing until insertion.
	if is_processing() or _repair.get(&"done") != 1:
		return
	if expert.data_step != NetworkExpert.DataStep.HUNT:
		return
	_start_pulses(red, data_pulse_seconds)
	_waves.start()


func _start_pulses(tint: Color, period: float) -> void:
	_period = period
	_elapsed = 0.0
	for pulse in _pulses:
		pulse.set_shader_parameter(&"albedo_color", tint)
		pulse.set_shader_parameter(&"emission_color", tint)
	_update_pulses()
	for part in _warning:
		part.material_override = _warning[part]
	set_process(true)


func _on_connected(index: int) -> void:
	if index == 2:
		_sparks.stop()
		return
	if index == 0:
		_sparks.stop()
	elif index == 1:
		_waves.stop()
	else:
		return
	set_process(false)
	for part in _normal:
		part.material_override = _normal[part]


func _process(delta: float) -> void:
	_elapsed = fmod(_elapsed + delta, _period)
	_update_pulses()


func _update_pulses() -> void:
	for i in _pulses.size():
		var phase := _elapsed / _period + float(i) / _pulses.size()
		var energy := lerpf(dim_energy, bright_energy, 0.5 + 0.5 * sin(TAU * phase))
		_pulses[i].set_shader_parameter(&"emission_energy", energy)
