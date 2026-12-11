extends Node3D
## Walk test (task 1.11): loads the greybox map unchanged, drops the test capsule on the hub
## PlayerStart, puts a real pushable block on the Memory marker and shows a small info label.
## Also holds the enemy walk map (1.10); show_navmesh draws it while the test runs.

const BLOCK := preload("res://world/interactables/pushable_block.tscn")

## Draw the enemy walk map (debug builds only). Same as Debug > Visible Navigation.
@export var show_navmesh := false

@onready var _world: Node3D = $World
@onready var _player: WalkTestPlayer = $WalkPlayer
@onready var _camera: WalkTestCamera = $WalkCamera
@onready var _info: Label = $Info/Label

var _start := Vector3.ZERO


func _ready() -> void:
	if show_navmesh:
		NavigationServer3D.set_debug_enabled(true)
	# Start on the hub marker.
	_start = (_world.get_node("Navigation/Hub/Markers/PlayerStart") as Node3D).global_position
	_player.global_position = _start
	# The map's static size capsule would stand in the way.
	_world.get_node("GreyboxPreview/PlayerReference").visible = false
	# A real block on the Memory marker, so the ledge can be tested. Only exists while the test runs.
	var block := BLOCK.instantiate() as Node3D
	add_child(block)
	block.global_position = (_world.get_node("Navigation/Memory/Markers/PushableBlock") as Node3D).global_position + Vector3(0, 0.5, 0)


func _physics_process(_delta: float) -> void:
	# Fell off the map: back to the start.
	if _player.global_position.y < -10.0:
		_player.global_position = _start
		_player.velocity = Vector3.ZERO


## Called by the InfoTimer signal five times a second, not every frame.
func _on_info_timer_timeout() -> void:
	var f := _camera.ground_footprint()
	var pos := _player.global_position
	_info.text = "FOV %d° (wheel: 30/45)  pitch %d°  distance %.0f m\n" % [roundi(_camera.fov), roundi(_camera.pitch_degrees), _camera.distance] \
		+ "screen on the ground: far %.1f m, at player %.1f m, near %.1f m wide\n" % [f.far_width, f.mid_width, f.near_width] \
		+ "visible ahead %.1f m, behind %.1f m\n" % [f.ahead, f.behind] \
		+ "position %.1f, %.1f, %.1f   on floor: %s   slope %.0f°" % [pos.x, pos.y, pos.z, "yes" if _player.is_on_floor() else "no", _player.floor_angle_degrees()]
