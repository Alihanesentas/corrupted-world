extends Node3D
## Worm test (5.5): the real player and camera in the hub with a swarm of three Worms (home in
## the north-east) and one Bug patrolling the north side, so the alarm can be seen going both
## ways. Same layout as bug_test: player.tscn is unchanged, this scene gives the player a
## NoiseEmitter and makes the sounds (steps, landing, attacks). The info lines show each
## enemy's state, the swarm's mode, FPS and the worst recent frame; a dead player is put back.

## Draw the enemy walk map (debug builds only).
@export var show_navmesh := false
## Draw each enemy's sight cone and hearing circle.
@export var show_perception := false
## Draw each alarm: a ring of its radius and a line to every enemy it warned.
@export var show_alarm := false
## Draw the places in the surround ring as small yellow balls.
@export var show_slots := false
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
@onready var _swarm: WormSwarm = $Enemies/Swarm
@onready var _status: Label = $Info/Lines/Status
## Writes the status line twice a second (FPS, worst frame, HP, last sound, alarm, kills).
@onready var _status_timer: Timer = $Info/StatusTimer
@onready var _states: WormStateLabel = $Info/Lines/States

var _start := Vector3.ZERO
var _was_on_floor := true
var _last_noise := "none yet"
var _last_alarm := "none yet"
var _kills := 0
## Longest frame (ms) since the info line was last written, to spot hitches.
var _worst_frame_ms := 0.0
var _last_frame_usec := 0


func _ready() -> void:
	if show_navmesh:
		NavigationServer3D.set_debug_enabled(true)
	_start = (_world.get_node("Navigation/Hub/Markers/PlayerStart") as Node3D).global_position
	_player.global_position = _start
	_world.get_node("GreyboxPreview/PlayerReference").visible = false
	_swarm.debug_draw = show_slots
	for e in _states.enemies:
		if show_perception and OS.is_debug_build():
			var drawer := PerceptionDebug.new()
			drawer.perception = e.perception
			e.perception.add_child(drawer)
		e.alarm.debug_draw = show_alarm
		e.alarm.alarm_raised.connect(_on_alarm_raised.bind(e.name))
	_swarm.swarm_alerted.connect(func(_p: Vector3) -> void: _states.update_text())
	_swarm.swarm_searching.connect(func(_p: Vector3) -> void: _states.update_text())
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


func _on_alarm_raised(_position: Vector3, alarmed: int, enemy_name: StringName) -> void:
	_last_alarm = "%s warned %d" % [enemy_name, alarmed]


func _on_enemy_killed(_id: StringName, _xp: int, _position: Vector3) -> void:
	_kills += 1


func _on_player_died() -> void:
	await get_tree().create_timer(player_respawn_time).timeout
	_player.global_position = _start
	_player.velocity = Vector3.ZERO
	_player_health.reset()


func _show_status() -> void:
	_status.text = "FPS %d   worst frame %.0f ms   player HP %d/%d   last sound %s   last alarm %s   kills %d\n(sounds: walk 2 m, run 5 m, land 6 m, attack 10 m)" \
		% [Engine.get_frames_per_second(), _worst_frame_ms, _player_health.current_hp, _player_health.max_hp, _last_noise, _last_alarm, _kills]
	_worst_frame_ms = 0.0
