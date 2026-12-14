extends Node3D
## Bug test (5.4): the real player and camera in the hub with two patrolling Bugs and a cover
## wall to hide behind. player.tscn is unchanged: this scene gives the player instance a
## NoiseEmitter and makes the sounds here (steps, landing, attacks), so the Bugs can hear.
## The info label shows each Bug's state, FPS and the worst recent frame; a dead player is
## put back at the start. Alarm (5.3): a Bug that starts a chase warns the other one if it is
## within 12 m (6 m through a wall); the info line shows the last alarm.

## Draw the enemy walk map (debug builds only).
@export var show_navmesh := false
## Draw each Bug's sight cone and hearing circle.
@export var show_perception := true
## Draw each alarm: a ring of its radius and a line to every Bug it warned (off by default).
@export var show_alarm := false
## Seconds before a dead player stands up again at the start.
@export var player_respawn_time := 1.5

@export_group("Noise (3.7)")
## Sound radii in metres, as agreed for the player (14 Dec 2026).
@export var walk_noise := 2.0
@export var run_noise := 5.0
@export var landing_noise := 6.0
@export var attack_noise := 10.0
## Ground speed (m/s) from which steps count as running.
@export var run_speed := 2.5
## Seconds between steps.
@export var walk_step_interval := 0.5
@export var run_step_interval := 0.35

@onready var _world: Node3D = $World
@onready var _player: Player = $Player
@onready var _player_health: HealthComponent = $Player/HealthComponent
@onready var _noise: NoiseEmitter = $Player/NoiseEmitter
@onready var _status: Label = $Info/Status
## Writes the status line twice a second (FPS, worst frame, HP, last sound, kills).
@onready var _status_timer: Timer = $Info/StatusTimer
@onready var _bugs: Array[Node] = $Bugs.get_children()

var _start := Vector3.ZERO
var _was_on_floor := true
var _last_noise := "none yet"
var _kills := 0
var _last_alarm := "none yet"
## Longest frame (ms) since the info line was last written, to spot hitches.
var _worst_frame_ms := 0.0
var _last_frame_usec := 0


func _ready() -> void:
	if show_navmesh:
		NavigationServer3D.set_debug_enabled(true)
	_start = (_world.get_node("Navigation/Hub/Markers/PlayerStart") as Node3D).global_position
	_player.global_position = _start
	_world.get_node("GreyboxPreview/PlayerReference").visible = false
	if show_perception and OS.is_debug_build():
		for bug: Bug in _bugs:
			var drawer := PerceptionDebug.new()
			drawer.perception = bug.perception
			bug.perception.add_child(drawer)
	for bug: Bug in _bugs:
		bug.alarm.debug_draw = show_alarm
		bug.alarm.alarm_raised.connect(_on_alarm_raised.bind(bug.name))
	Events.noise_emitted.connect(_on_noise_emitted)
	Events.enemy_killed.connect(_on_enemy_killed)
	_player_health.died.connect(_on_player_died)
	_status_timer.timeout.connect(_show_status)
	_show_status()


## Only measures; the label is written by the timer, not every frame.
func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	if _last_frame_usec > 0:
		_worst_frame_ms = maxf(_worst_frame_ms, (now - _last_frame_usec) / 1000.0)
	_last_frame_usec = now


func _physics_process(_delta: float) -> void:
	if _player.global_position.y < -10.0:
		_player.global_position = _start
		_player.velocity = Vector3.ZERO
	_update_step_noise()


## Steps repeat while the player moves on the floor; landing is one sound.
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


## Stand-in until the player makes its own attack sounds.
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("attack_light") or event.is_action_pressed("attack_heavy"):
		_noise.emit_noise(attack_noise)


func _on_noise_emitted(_position: Vector3, radius: float, _source: Node3D) -> void:
	_last_noise = "%.0f m" % radius


func _on_alarm_raised(_position: Vector3, alarmed: int, bug_name: StringName) -> void:
	_last_alarm = "%s warned %d" % [bug_name, alarmed]


func _on_enemy_killed(_id: StringName, _xp: int, _position: Vector3) -> void:
	_kills += 1


func _on_player_died() -> void:
	await get_tree().create_timer(player_respawn_time).timeout
	_player.global_position = _start
	_player.velocity = Vector3.ZERO
	_player_health.reset()


func _show_status() -> void:
	_status.text = "FPS %d   worst frame %.0f ms   player HP %d/%d   last sound %s   last alarm %s   Bugs killed %d\n(sounds: walk 2 m, run 5 m, land 6 m, attack 10 m)" \
		% [Engine.get_frames_per_second(), _worst_frame_ms, _player_health.current_hp, _player_health.max_hp, _last_noise, _last_alarm, _kills]
	_worst_frame_ms = 0.0
