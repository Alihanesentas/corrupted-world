class_name WallSwitch
extends Node
## A lever that opens a SlidingBarrier, once (7.1: the switch beside Memory's hidden wall).
## Interact: the lever flips back, away from the player and toward the wall; its status light and
## a small floor light in front turn from white to blue (the floor is green) and the barrier
## opens; then the prompt is off. The floor light makes the small prop readable under the ASCII
## filter. Put it under the switch prop, beside its Interactable.
## With required_region set, the lever stays shut until that region's terminal is repaired
## (RegionState): a press only shows denied_text on its AccessNotice.

## The lever was pulled (or started pulled).
signal pulled
## Pressed while its region is still broken: nothing moved.
signal denied

@export var interactable: Interactable
## What the lever opens.
@export var barrier: SlidingBarrier
## Prompt verb: "[E] Pull".
@export var action_text: String = "Pull"
## Region whose terminal must be repaired first: &"memory", &"network" or &"storage".
## Empty: the lever always works.
@export var required_region: StringName = &""
## Shown for a few seconds when the lever is pressed too early.
@export_multiline var denied_text: String = "ACCESS DENIED. Repair this region's terminal first. Then this passage will open."
## Where denied_text shows. Empty: the press is only refused.
@export var notice: AccessNotice
## A CircuitLock that must be wired first (12.4): while it wants its circuit, a press opens the
## circuit panel instead of pulling. Empty: the lever pulls as before.
@export var circuit_lock: CircuitLock

@export_group("Look")
## The lever arm that flips. Empty: no motion.
@export var lever: Node3D
## Lever tilt before the pull, in degrees around its X axis: positive leans it to the front of
## the prop, toward the player. Set on ready (the prop's own lever leans back).
@export_range(-90.0, 90.0, 1.0) var ready_angle_deg: float = 30.0
## Lever tilt after the pull: negative leans it to the back, away from the player, toward the wall.
@export_range(-90.0, 90.0, 1.0) var pulled_angle_deg: float = -30.0
## Seconds the lever takes to flip.
@export_range(0.0, 2.0, 0.05) var lever_time: float = 0.25
## The small light on the prop that turns pulled_color. Empty: no change.
@export var status_light: MeshInstance3D
## Glow of the status light after the pull.
@export_range(0.0, 16.0, 0.1) var status_energy: float = 3.0

@export_group("Floor light")
## Light that pools on the floor in front of the switch. Empty: no light.
## Keep light_range short enough that it does not reach past the wall behind the switch.
@export var floor_light: OmniLight3D
## Colour before the pull.
@export var ready_color: Color = Color(0.92, 0.95, 0.92)
## Colour after the pull, also the status light's. Not green: the floor is green. A light blue:
## the green floor reflects little pure blue, so a dark blue pool hardly shows.
@export var pulled_color: Color = Color(0.55, 0.75, 1.0)
@export_range(0.0, 16.0, 0.05) var light_energy: float = 12.0
## Radius in metres.
@export_range(0.2, 6.0, 0.05) var light_range: float = 1.6

@export_group("Debug")
## Starts pulled: the barrier opens right away.
@export var start_pulled: bool = false

var _pulled: bool = false


func _ready() -> void:
	interactable.action_text = action_text
	interactable.interacted.connect(_on_interacted)
	_light_floor(ready_color)
	if lever:
		lever.rotation.x = deg_to_rad(ready_angle_deg)
	if start_pulled:
		pull.call_deferred()


func is_pulled() -> bool:
	return _pulled


## Its region is not repaired yet: a press is refused.
func is_locked() -> bool:
	return not required_region.is_empty() and not RegionState.is_repaired(required_region)


## Pulls the lever and opens the barrier; does nothing the second time.
func pull() -> void:
	if _pulled:
		return
	_pulled = true
	interactable.enabled = false
	if lever:
		create_tween().tween_property(lever, ^"rotation:x", deg_to_rad(pulled_angle_deg), lever_time)
	_light_status()
	_light_floor(pulled_color)
	if barrier:
		barrier.open()
	pulled.emit()


func _on_interacted(_actor: Node3D) -> void:
	if is_locked():
		if notice:
			notice.show_text(denied_text)
		denied.emit()
		return
	if circuit_lock and circuit_lock.wants_circuit():
		circuit_lock.open_lock()
		return
	pull()


## Status light glows pulled_color, on its own copy (the shared material stays white).
func _light_status() -> void:
	if status_light == null:
		return
	var base := status_light.get_active_material(0) as StandardMaterial3D
	var glow := base.duplicate() as StandardMaterial3D if base else StandardMaterial3D.new()
	glow.albedo_color = pulled_color
	glow.emission_enabled = true
	glow.emission = pulled_color
	glow.emission_energy_multiplier = status_energy
	status_light.material_override = glow


func _light_floor(color: Color) -> void:
	if floor_light == null:
		return
	floor_light.omni_range = light_range
	floor_light.light_energy = light_energy
	floor_light.light_color = color
