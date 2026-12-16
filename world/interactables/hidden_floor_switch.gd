class_name HiddenFloorSwitch
extends Node3D
## A pressure plate hidden under a pushable block (7.1: Storage's south-east dead end). While the
## block covers it, it is invisible and feels nothing. Once the block has been pushed far enough
## away it shows up for good (plate and floor light), and the first player who steps on it
## presses it: the plate sinks, the light turns from white to pressed_color and the barrier opens.
## Only the player presses it (the trigger's mask), never the block or an enemy.

## The block moved off: the plate is visible and can be pressed.
signal revealed
## A player stepped on the plate; the barrier is opening.
signal pressed

## What hides the plate: the pushable block (a RigidBody3D pushed by PropPusher).
@export var cover: Node3D
## Horizontal distance (metres) between the cover and the plate's centre that uncovers it.
## Block half size (0.5) + plate half size (0.4) + a little: the plate is fully clear.
@export_range(0.1, 5.0, 0.05) var reveal_distance: float = 1.0
## Opens when the plate is pressed.
@export var barrier: SlidingBarrier
## Area3D on the plate; its mask must hold only the player layer.
@export var trigger: Area3D
## Everything that appears on reveal (plate mesh, glow ring, floor light).
@export var visuals: Node3D
## The part that sinks when pressed.
@export var plate: Node3D
## How far the plate sinks when pressed (metres).
@export_range(0.0, 0.2, 0.005) var press_depth: float = 0.03
## Light that pools around the plate so it reads under the ASCII filter. Empty: no light.
@export var floor_light: OmniLight3D
@export var ready_color: Color = Color(0.92, 0.95, 0.92)
## Storage's amber.
@export var pressed_color: Color = Color(1.0, 0.7, 0.3)

var _revealed: bool = false
var _pressed: bool = false


func _ready() -> void:
	visuals.visible = false
	trigger.monitoring = false
	trigger.body_entered.connect(_on_body_entered)
	if floor_light:
		floor_light.light_color = ready_color


func _physics_process(_delta: float) -> void:
	var offset := cover.global_position - global_position
	if Vector2(offset.x, offset.z).length() >= reveal_distance:
		reveal()


func is_revealed() -> bool:
	return _revealed


func is_pressed() -> bool:
	return _pressed


## Shows the plate and starts listening for the player; stays revealed even if the block
## comes back. Does nothing the second time.
func reveal() -> void:
	if _revealed:
		return
	_revealed = true
	set_physics_process(false)
	visuals.visible = true
	trigger.set_deferred(&"monitoring", true)
	revealed.emit()


## Sinks the plate, turns the light and opens the barrier, once.
func press() -> void:
	if _pressed or not _revealed:
		return
	_pressed = true
	plate.position.y -= press_depth
	if floor_light:
		floor_light.light_color = pressed_color
	barrier.open()
	pressed.emit()


func _on_body_entered(_body: Node3D) -> void:
	press()
