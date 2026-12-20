extends Node3D
## Drives Memory's RAM faults, tower alignment and one-time cleanup of the floor.

const REGION := &"memory"

@export var fade_seconds: float = 2.0
@export_range(-40.0, 0.0, 0.5) var tower_click_db: float = -5.0
## Centre of the LED on the entrance-facing clip, in slab coordinates.
@export var warning_offset := Vector3(-4.05, 1.33, 0.0)

@onready var _slabs: Node3D = $"../Slabs"
@onready var _fallen: RepeatMesh = $"../FallenChips"
@onready var _warnings: RepeatMesh = $Warnings
@onready var _tower_card: Node3D = $"../Landmark/Card"

var fault_amount: float = 1.0
var _chips: Array[MultiMeshInstance3D] = []
var _leds: MultiMeshInstance3D
var _debris: MultiMesh
var _repaired: bool = false
var _leaking: bool = false
var _fade: Tween


func _ready() -> void:
	var placements: Array[Transform3D] = []
	for slab: Node3D in _slabs.get_children():
		var chips := _draw(slab.get_node(^"Chips") as RepeatMesh)
		# Visit all ten phases in steps of three so neighbours blink apart.
		chips.set_instance_shader_parameter(&"slab_phase", 0.3 * _chips.size())
		_chips.append(chips)
		placements.append(slab.transform.translated_local(warning_offset))
	_warnings.transforms = placements
	_leds = _draw(_warnings)
	_leds.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_debris = _draw(_fallen).multimesh

	_repaired = RegionState.is_repaired(REGION) or _pending_repair()
	_set_fault(0.0 if _repaired else 1.0)
	_fallen.visible = not _repaired
	if _repaired:
		_tower_card.rotation.z = 0.0
		_settle_loaded_light.call_deferred()
	Events.region_repaired.connect(_on_repair)
	Events.system_event_started.connect(_on_event_started)
	Events.system_event_finished.connect(_on_event_finished)


func _draw(batch: RepeatMesh) -> MultiMeshInstance3D:
	# RepeatMesh builds its draw node as the first internal child in _ready.
	return batch.get_child(0, true) as MultiMeshInstance3D


func _pending_repair() -> bool:
	# World enters before SaveController, which replays repairs a few frames later.
	if SaveRepo.restore_hash.is_empty():
		return false
	var snapshot: Dictionary = SaveRepo.find(SaveRepo.restore_hash).get("state", {})
	return String(REGION) in snapshot.get("regions", [])


func _settle_loaded_light() -> void:
	# Lighting is the sibling after World. Use its instant load path before the first draw.
	for light in get_tree().get_nodes_in_group(RegionLight.GROUP):
		if light is RegionLight and light.region_id == REGION:
			light._calm(true)


func _on_repair(region_id: StringName) -> void:
	if region_id != REGION or _repaired:
		return
	_repaired = true
	_clear_fault()
	# Only the card pivots. A later leak cannot interrupt or replay this first repair.
	var alignment := create_tween()
	alignment.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	alignment.tween_property(_tower_card, ^"rotation:z", 0.0, fade_seconds)
	alignment.tween_callback(_play_tower_click)
	# The floor stays clean even if a system event interrupts the repair.
	create_tween().tween_method(_set_debris, 1.0, 0.0, fade_seconds)


func _play_tower_click() -> void:
	Sfx.play(&"ui/gen/toggle_1", _tower_card.global_position, tower_click_db)


func _on_event_started(region_id: StringName, _title: String) -> void:
	if region_id != REGION or not _repaired or _leaking:
		return
	_leaking = true
	if _fade:
		_fade.kill()
	_set_fault(1.0)


func _on_event_finished(region_id: StringName) -> void:
	if region_id != REGION or not _leaking:
		return
	_leaking = false
	_clear_fault()


func _clear_fault() -> void:
	# Same pausable, linear transition as RegionLight.
	_fade = create_tween()
	_fade.tween_method(_set_fault, fault_amount, 0.0, fade_seconds)


func _set_fault(amount: float) -> void:
	fault_amount = amount
	for chips in _chips:
		chips.set_instance_shader_parameter(&"fault_amount", amount)
	_leds.set_instance_shader_parameter(&"fault_amount", amount)
	_warnings.visible = amount > 0.0
	if _warnings.visible:
		_shrink(_leds.multimesh, _warnings.transforms, amount, _warnings.mesh.get_aabb().size.y * 0.5)


func _set_debris(amount: float) -> void:
	_fallen.visible = amount > 0.0
	if _fallen.visible:
		_shrink(_debris, _fallen.transforms, amount, _fallen.mesh.get_aabb().size.y * 0.5)


func _shrink(batch: MultiMesh, originals: Array[Transform3D], amount: float, half_height: float) -> void:
	# Scale around each base. The ASCII twin shares this MultiMesh, including its transforms.
	for i in originals.size():
		var placement := originals[i]
		placement.basis = placement.basis.scaled(Vector3.ONE * amount)
		placement.origin.y -= half_height * (1.0 - amount)
		batch.set_instance_transform(i, placement)
