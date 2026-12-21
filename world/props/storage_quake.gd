## Runs Storage's shelf failures from the shard assignment until the terminal repair.
extends Node3D

const Contents := preload("res://world/props/storage_rack_contents.gd")
const FallingItems := preload("res://world/props/storage_falling_items.gd")
const REGION := &"storage"
const INITIAL_EMPTY: Array[int] = [10, 36, 26]
const ROOM_HALF_SIZE := 20.0

@export_range(1.0, 60.0) var interval: float = 8.0
@export_range(1, 62) var waves: int = 16
@export var nearby_radius: float = 6.0
@export var fall_seconds := Vector2(0.45, 0.85)
@export var damage: int = 8
## Fraction of the visible height, so zooming in does not amplify the motion.
@export_range(0.0, 0.04, 0.001) var shake_strength: float = 0.018
@export_range(0.1, 2.0) var shake_seconds: float = 1.0
@export var shake_hz: float = 5.0

@onready var _shelves := get_node_or_null(^"../../Storage/Dress/Shelves") as ShelfRows
@onready var _player := get_tree().get_first_node_in_group(&"player") as Player
@onready var _camera := get_node_or_null(^"../../../../CameraRig") as CameraRig
@onready var _terminal: RepairTerminal = $"../RepairTerminal/Repair"

var contents := Contents.new()
var falling := FallingItems.new()
var remaining: Array[int] = []
var active: bool = false
var repaired: bool = false
var time_left: float
var _waves_left: int
var _shake_left: float = 0.0
var _shake_offset := Vector2.ZERO
var _rng := RandomNumberGenerator.new()
var _capsule: CapsuleShape3D


func _ready() -> void:
	set_process(false)
	set_physics_process(false)
	if not _shelves or not contents.bind(_shelves):
		return
	if _player:
		_capsule = (_player.get_node(^"CollisionShape3D") as CollisionShape3D).shape as CapsuleShape3D
	if _camera:
		# Apply the room offset after CameraRig writes its combat shake each frame.
		process_priority = _camera.process_priority + 1
	_rng.randomize()
	_terminal.repaired.connect(_on_repair.bind(REGION))
	Events.shard_collected.connect(_on_shard)
	Events.region_repaired.connect(_on_repair)
	# World enters before SaveController replays the snapshot and clears its hash.
	var snapshot: Dictionary = {}
	if not SaveRepo.restore_hash.is_empty():
		snapshot = SaveRepo.find(SaveRepo.restore_hash).get("state", {})
	_apply_snapshot(snapshot)


func _apply_snapshot(snapshot: Dictionary) -> void:
	if _terminal.is_repaired() or RegionState.is_repaired(REGION) or "storage" in snapshot.get("regions", []):
		_on_repair(REGION)
		return
	for rack in INITIAL_EMPTY:
		contents.hide(rack)
	if _quest_started(snapshot):
		_start()


func _quest_started(snapshot: Dictionary) -> bool:
	var experts: Dictionary = snapshot.get("experts", {})
	var saved: Dictionary = experts.get("storage", {})
	return bool(saved.get("done", false)) or int(saved.get("phase", 0)) in [
		ExpertNPC.Phase.QUEST, ExpertNPC.Phase.EXERCISE, ExpertNPC.Phase.DONE]


func _on_shard(region: StringName, count: int, _total: int, _line: String) -> void:
	if region == REGION and count == 0:
		_start()


func _start() -> void:
	if active or repaired:
		return
	active = true
	time_left = interval
	for rack in contents.places.size():
		if not contents.empty.has(rack):
			remaining.append(rack)
	# Fisher-Yates with a private RNG so a quake cannot change enemy randomness.
	for i in range(remaining.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var swap := remaining[i]
		remaining[i] = remaining[j]
		remaining[j] = swap
	_waves_left = mini(waves, remaining.size())
	set_physics_process(true)


func _physics_process(delta: float) -> void:
	# Reconcile on resume even if the terminal finished while the world was paused.
	if _terminal.is_repaired() or RegionState.is_repaired(REGION):
		_on_repair(REGION)
		return
	if not is_instance_valid(_player):
		return
	var feet := _shelves.to_local(_player.global_position)
	var inside := absf(feet.x) <= ROOM_HALF_SIZE and absf(feet.z) <= ROOM_HALF_SIZE
	if inside:
		_tick(delta, feet)
	elif _shake_left > 0.0:
		_stop_shake()
	if not falling.airborne.is_empty():
		falling.advance(delta, feet, _capsule, _player.health if inside else null, damage)


func _tick(delta: float, feet: Vector3) -> void:
	time_left -= delta
	if time_left <= 0.0:
		time_left += interval
		_shake_left = shake_seconds
		set_process(_camera != null)
		_release_wave(feet)


func _process(delta: float) -> void:
	# CameraRig has just replaced both lens offsets. The ASCII mask copies them before drawing.
	_shake_offset = Vector2.ZERO
	_shake_left -= delta
	if _shake_left <= 0.0:
		_stop_shake()
		return
	var lens := _camera.camera
	var elapsed := shake_seconds - _shake_left
	var t := elapsed / shake_seconds
	var envelope := smoothstep(0.0, 0.08, t) * (1.0 - smoothstep(0.55, 1.0, t))
	var phase := TAU * shake_hz * elapsed
	var height := 2.0 * _camera.distance * tan(deg_to_rad(lens.fov) * 0.5)
	var motion := Vector2(sin(phase), 0.38 * sin(phase * 1.4))
	_shake_offset = motion * height * shake_strength * envelope * Settings.get_shake()
	lens.h_offset += _shake_offset.x
	lens.v_offset += _shake_offset.y


func _stop_shake() -> void:
	set_process(false)
	_shake_left = 0.0
	# The terminal pauses the rig, so undo only Storage's contribution immediately.
	if _camera and not _shake_offset.is_zero_approx():
		_camera.camera.h_offset -= _shake_offset.x
		_camera.camera.v_offset -= _shake_offset.y
	_shake_offset = Vector2.ZERO


func _release_wave(feet: Vector3) -> void:
	if remaining.is_empty():
		return
	falling.hit = false
	# 62 over 16 waves gives fourteen groups of four, then two of three.
	var count := ceili(float(remaining.size()) / _waves_left)
	_waves_left -= 1
	# Prefer a rack within falling distance, then the first nearby one in shuffled order.
	var nearby := -1
	for index in remaining.size():
		var offset := contents.places[remaining[index]].inverse() * feet
		if Vector2(offset.x, offset.z).length_squared() > nearby_radius * nearby_radius:
			continue
		if nearby == -1:
			nearby = index
		if absf(offset.x) <= 1.0 and absf(offset.z) <= 2.0:
			nearby = index
			break
	if nearby >= 0:
		var rack: int = remaining.pop_at(nearby)
		falling.release(contents, rack, _rng, fall_seconds)
		count -= 1
	for i in count:
		var rack: int = remaining.pop_front()
		falling.release(contents, rack, _rng, fall_seconds)


func _on_repair(region: StringName) -> void:
	if region != REGION or repaired:
		return
	repaired = true
	active = false
	set_physics_process(false)
	_stop_shake()
	remaining.clear()
	falling.airborne.clear()
	contents.restore()
