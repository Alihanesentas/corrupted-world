class_name Checkpoint
extends Area3D
## Respawn point (4.9). The first time the player steps in, it lights up and
## announces itself on Events.checkpoint_reached; GameState remembers the Spawn
## marker and the player comes back there after dying. Touching another
## checkpoint dims this one. Layer: interactable (8). Mask: player (2).

## Unique in the level; empty = the node's name.
@export var id: StringName
## Full HP every time the player steps in (decided 18 Dec 2026, x: on).
@export var heal_on_touch: bool = true
@export var idle_colour: Color = Color(0.45, 0.5, 0.55)
@export var active_colour: Color = Color(0.35, 1.0, 0.65)
## Ring turns per second while active.
@export var spin_speed: float = 0.4

var is_active: bool = false
var _material := StandardMaterial3D.new()

@onready var _spawn: Marker3D = $Spawn
@onready var _visual: Node3D = $Visual
@onready var _ring: MeshInstance3D = $Visual/Ring
@onready var _parts: Array[MeshInstance3D] = [$Visual/Base, $Visual/Ring, $Visual/Beam]
@onready var _beam: MeshInstance3D = $Visual/Beam


func _ready() -> void:
	if id == &"":
		id = StringName(name)
	monitorable = false
	_material.emission_enabled = true
	for part in _parts:
		part.material_override = _material
	_show(false)
	body_entered.connect(_on_body_entered)
	Events.checkpoint_reached.connect(_on_checkpoint_reached)


func _process(delta: float) -> void:
	if is_active:
		_ring.rotate_y(TAU * spin_speed * delta)


## Where the player comes back: the Spawn marker; the player faces its +Z.
func spawn_transform() -> Transform3D:
	return _spawn.global_transform


func activate() -> void:
	if is_active:
		return
	Events.checkpoint_reached.emit(id, spawn_transform())


func _on_body_entered(body: Node3D) -> void:
	if not body.is_in_group(&"player"):
		return
	if heal_on_touch:
		var health := body.get_node_or_null(^"HealthComponent") as HealthComponent
		if health and not health.is_dead():
			health.heal(health.max_hp)
	activate()


## Every checkpoint hears every activation: the named one lights, the rest dim.
func _on_checkpoint_reached(reached_id: StringName, _spawn_at: Transform3D) -> void:
	var mine := reached_id == id
	if mine and not is_active:
		_pulse()
	_show(mine)


func _show(active: bool) -> void:
	is_active = active
	var c := active_colour if active else idle_colour
	_material.albedo_color = c
	_material.emission = c
	_material.emission_energy_multiplier = 2.0 if active else 0.4
	_beam.visible = active


func _pulse() -> void:
	_visual.scale = Vector3.ONE * 1.4
	create_tween().tween_property(_visual, ^"scale", Vector3.ONE, 0.35) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
