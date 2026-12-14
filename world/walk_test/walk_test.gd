extends Node3D
## Walk test (task 1.11): loads the greybox map unchanged, drops the test capsule on the hub
## PlayerStart, puts a real pushable block on the Memory marker and shows a small info label.
## Also holds the enemy walk map (1.10); show_navmesh draws it while the test runs.
## The capsule makes sounds through a NoiseEmitter (3.7) so the radii can be seen as rings:
## steps while moving, landing, and dodge / attack / interact as stand-ins for dodge, hit, door.
## A Watcher with a Perception (5.1) stands north of the start, sweeping toward it, with a cover
## wall to hide behind; the info label shows what it sees and hears.
## A blue Follower with EnemyNavigation (5.2) chases the player on the walk map; F switches it.

const BLOCK := preload("res://world/interactables/pushable_block.tscn")

## Draw the enemy walk map (debug builds only). Same as Debug > Visible Navigation.
@export var show_navmesh := false

@export_group("Noise (3.7)")
## Sound radii in metres, as agreed for the player (14 Dec 2026).
@export var walk_noise := 2.0
@export var run_noise := 5.0
@export var landing_noise := 6.0
@export var dodge_noise := 4.0
@export var hit_noise := 10.0
@export var door_noise := 8.0
## Ground speed (m/s) from which steps count as running.
@export var run_speed := 2.5
## Seconds between steps.
@export var walk_step_interval := 0.5
@export var run_step_interval := 0.35

@export_group("Perception (5.1)")
## Where the watcher and the cover wall stand, from the player start (metres; -Z = north).
@export var watcher_offset := Vector3(0, 0, -10)
@export var cover_offset := Vector3(3, 1.25, -5)

@export_group("Navigation (5.2)")
## Where the follower starts, from the player start (metres).
@export var follower_offset := Vector3(-4, 0, 2)

@onready var _world: Node3D = $World
@onready var _player: WalkTestPlayer = $WalkPlayer
@onready var _camera: WalkTestCamera = $WalkCamera
@onready var _info: Label = $Info/Label
@onready var _noise: NoiseEmitter = $WalkPlayer/NoiseEmitter
@onready var _watcher: Node3D = $Watcher
@onready var _perception: Perception = $Watcher/Perception
@onready var _cover: Node3D = $Cover
@onready var _follower: WalkTestFollower = $Follower

var _start := Vector3.ZERO
var _was_on_floor := true
var _last_noise_radius := 0.0
var _last_noise_msec := 0
var _last_heard_msec := -1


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
	Events.noise_emitted.connect(_on_noise_emitted)
	# The watcher looks south, at the start, and sweeps from there.
	_watcher.global_position = _start + watcher_offset
	_watcher.set_base_yaw(PI)
	_cover.global_position = _start + cover_offset
	_follower.global_position = _start + follower_offset
	_perception.noise_heard.connect(_on_watcher_heard)


func _physics_process(_delta: float) -> void:
	# Fell off the map: back to the start.
	if _player.global_position.y < -10.0:
		_player.global_position = _start
		_player.velocity = Vector3.ZERO
	_update_step_noise()


## Steps repeat while the capsule moves on the floor; landing is one sound.
func _update_step_noise() -> void:
	var on_floor := _player.is_on_floor()
	var ground_speed := Vector2(_player.velocity.x, _player.velocity.z).length()
	if on_floor and ground_speed > 0.1:
		var running := ground_speed >= run_speed
		_noise.repeat_interval = run_step_interval if running else walk_step_interval
		_noise.start_repeating(run_noise if running else walk_noise)
	else:
		_noise.stop_repeating()
	if on_floor and not _was_on_floor:
		_noise.emit_noise(landing_noise)
	_was_on_floor = on_floor


## Stand-ins until the real dodge, hits and doors exist.
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("dodge"):
		_noise.emit_noise(dodge_noise)
	elif event.is_action_pressed("attack_light") or event.is_action_pressed("attack_heavy"):
		_noise.emit_noise(hit_noise)
	elif event.is_action_pressed("interact"):
		_noise.emit_noise(door_noise)


func _on_watcher_heard(_position: Vector3, _source: Node3D) -> void:
	_last_heard_msec = Time.get_ticks_msec()


func _on_noise_emitted(_position: Vector3, radius: float, _source: Node3D) -> void:
	_last_noise_radius = radius
	_last_noise_msec = Time.get_ticks_msec()


## Called by the InfoTimer signal five times a second, not every frame.
func _on_info_timer_timeout() -> void:
	var f := _camera.ground_footprint()
	var pos := _player.global_position
	_info.text = "FOV %d° (wheel: 30/45)  pitch %d°  distance %.0f m\n" % [roundi(_camera.fov), roundi(_camera.pitch_degrees), _camera.distance] \
		+ "screen on the ground: far %.1f m, at player %.1f m, near %.1f m wide\n" % [f.far_width, f.mid_width, f.near_width] \
		+ "visible ahead %.1f m, behind %.1f m\n" % [f.ahead, f.behind] \
		+ "position %.1f, %.1f, %.1f   on floor: %s   slope %.0f°\n" % [pos.x, pos.y, pos.z, "yes" if _player.is_on_floor() else "no", _player.floor_angle_degrees()] \
		+ "noise: last %.0f m, %.1f s ago   (move, jump, dodge, attack, interact = door)\n" % [_last_noise_radius, (Time.get_ticks_msec() - _last_noise_msec) / 1000.0] \
		+ "watcher: suspicion %.2f   sees you: %s   noticed: %s   heard you: %s" % [_perception.suspicion, "yes" if _perception.can_see_target else "no", "YES" if _perception.is_alerted else "no", "never" if _last_heard_msec < 0 else "%.1f s ago" % ((Time.get_ticks_msec() - _last_heard_msec) / 1000.0)] \
		+ "\nfollower (F): %s   speed %.1f m/s   last: %s" % ["on" if _follower.following else "off", _follower.walker.get_speed(), _follower.last_event]
