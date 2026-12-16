extends Node
## Adaptive techno (10.2), the `Music` autoload (audio/music.tscn). The six game stems
## play together from the start in one AudioStreamSynchronized, so they never drift;
## this node only fades their volumes, it never restarts them. What it listens to:
## GameState phase (menu loop, pause), every landed hit (heat: the beat comes in),
## player health under low_share (danger layer + muffle), death and respawn, and a
## takedown's killing blow (drop sting). MusicMix turns that into layer volumes.
## Fades run in real time, so slow motion and pause do not bend them.

@export var mix: MusicMix = MusicMix.new()
## The six loops in MusicMix.LAYERS order (pad, perc, kick, bass, lead, danger).
@export var stems: Array[AudioStream] = []
@export var menu_stem: AudioStream
@export var sting: AudioStream
@export var bus: StringName = &"Music"

@export_group("Heat")
## Heat added by a hit and by a killing hit (heat is 0-1).
@export var heat_per_hit: float = 0.12
@export var heat_per_kill: float = 0.3
## A takedown sets heat to at least this.
@export var takedown_heat: float = 0.8
## Seconds after the last hit before heat starts to fall, and how fast it falls per second.
@export var heat_hold: float = 4.0
@export var heat_decay: float = 0.12

@export_group("Fades")
## Volume (0-1) a layer moves per real second toward its target.
@export var fade_speed: float = 1.2
## Under this share of max HP the danger layer plays and the low-pass closes a little.
@export_range(0.0, 1.0) var low_share: float = 0.3
@export var near_death_cutoff: float = 2500.0
@export var pause_cutoff: float = 700.0
@export var sting_volume_db: float = 0.0

var heat: float = 0.0
var boss: bool = false
var low_health: bool = false
var dead: bool = false
## Current volume (0-1) per layer and &"menu".
var volumes: Dictionary = {}

var _phase: int = GameState.Phase.PLAYING
var _last_hit_ms: int = -100000
var _game: AudioStreamPlayer
var _sync: AudioStreamSynchronized
var _menu: AudioStreamPlayer
var _sting: AudioStreamPlayer
var _cutoff: float = 20000.0
var _bus_index: int = -1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # keeps fading while the game is paused
	_bus_index = AudioServer.get_bus_index(bus)
	_build_players()
	_phase = GameState.current
	for layer in volumes:
		volumes[layer] = target_volumes()[layer]  # start at the right mix, no fade-in
	_apply()
	GameState.state_changed.connect(_on_state_changed)
	Events.hit_landed.connect(_on_hit_landed)
	Events.player_health_changed.connect(_on_health_changed)
	Events.player_died.connect(func() -> void: dead = true)
	Events.player_respawned.connect(func(_p: Vector3) -> void: dead = false)
	Events.takedown_started.connect(func(_n: String) -> void: _heat_up(0.0, takedown_heat))
	Events.takedown_impact.connect(_on_takedown_impact)


## The boss fight (9.3) keeps the music at full heat until it is over.
func set_boss(on: bool) -> void:
	boss = on


func target_volumes() -> Dictionary:
	var fight := 1.0 if boss else heat
	return mix.targets(_phase, fight, low_health, dead)


func _process(delta: float) -> void:
	var real := delta / Engine.time_scale if Engine.time_scale > 0.0 else delta
	if _phase != GameState.Phase.PAUSED and Time.get_ticks_msec() - _last_hit_ms > heat_hold * 1000.0:
		heat = maxf(heat - heat_decay * real, 0.0)
	var want := target_volumes()
	for layer in volumes:
		volumes[layer] = move_toward(volumes[layer], want[layer], fade_speed * real)
	_cutoff = lerpf(_cutoff, _target_cutoff(), 1.0 - exp(-4.0 * real))
	_apply()


func _build_players() -> void:
	_sync = AudioStreamSynchronized.new()
	_sync.stream_count = stems.size()
	for i in stems.size():
		_loop(stems[i])
		_sync.set_sync_stream(i, stems[i])
		volumes[MusicMix.LAYERS[i]] = 0.0
	_loop(menu_stem)
	volumes[&"menu"] = 0.0
	_game = _player(_sync, "Game")
	_menu = _player(menu_stem, "Menu")
	_sting = _player(sting, "Sting")
	_sting.volume_db = sting_volume_db
	# Headless runs (tests, check.sh) have no sound card: the dummy driver never retires a
	# playback, so a stream left playing is reported as leaked at exit. Fades still run.
	if DisplayServer.get_name() != "headless":
		_game.play()
		_menu.play()


func _player(stream: AudioStream, node_name: String) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.name = node_name
	player.stream = stream
	player.bus = bus
	add_child(player)
	return player


func _loop(stream: AudioStream) -> void:
	if stream is AudioStreamOggVorbis:
		stream.loop = true


## Volumes -> the stream (dB per layer), the menu player and the bus low-pass.
func _apply() -> void:
	for i in _sync.stream_count:
		_sync.set_sync_stream_volume(i, linear_to_db(maxf(volumes[MusicMix.LAYERS[i]], 0.0001)))
	_menu.volume_db = linear_to_db(maxf(volumes[&"menu"], 0.0001))
	if _bus_index >= 0 and AudioServer.get_bus_effect_count(_bus_index) > 0:
		var filter := AudioServer.get_bus_effect(_bus_index, 0) as AudioEffectLowPassFilter
		if filter:
			filter.cutoff_hz = _cutoff
			AudioServer.set_bus_effect_enabled(_bus_index, 0, _cutoff < 19000.0)


func _target_cutoff() -> float:
	if _phase == GameState.Phase.PAUSED:
		return pause_cutoff
	if low_health and not dead:
		return near_death_cutoff
	return 20000.0


func _heat_up(amount: float, at_least: float = 0.0) -> void:
	heat = clampf(maxf(heat + amount, at_least), 0.0, 1.0)
	_last_hit_ms = Time.get_ticks_msec()


func _on_state_changed(_previous: int, current: int) -> void:
	_phase = current
	if current == GameState.Phase.MENU:  # a new run starts calm
		heat = 0.0
		boss = false
		low_health = false
		dead = false


func _on_hit_landed(_hitbox: Hitbox, _hurtbox: Hurtbox, killed: bool) -> void:
	_heat_up(heat_per_kill if killed else heat_per_hit)


func _on_health_changed(current_hp: int, max_hp: int) -> void:
	low_health = current_hp > 0 and max_hp > 0 and float(current_hp) / max_hp < low_share


func _on_takedown_impact(_position: Vector3, _strength: float, final: bool) -> void:
	if final:
		_heat_up(0.0, 1.0)
		if DisplayServer.get_name() != "headless":
			_sting.play()
