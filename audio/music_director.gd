extends Node
## Adaptive techno (10.2), the `Music` autoload (audio/music.tscn). The eight game stems
## play together from the start in one AudioStreamSynchronized, so they never drift;
## this node only fades their volumes, it never restarts them. What it listens to:
## GameState phase (menu loop, pause), every landed hit and how many enemies are fighting
## the player (MusicHeat: the crescendo), player health under low_share (danger layer +
## muffle), death and respawn, a takedown's killing blow (drop sting), talks and puzzles
## (calm puzzle layer). MusicMix turns that into layer volumes. The Music bus low-pass
## opens with heat. Fades run in real time, so slow motion and pause do not bend them.

@export var mix: MusicMix = MusicMix.new()
@export var heat_rules: MusicHeat = MusicHeat.new()
## The eight loops in MusicMix.LAYERS order (pad, perc, kick, bass, lead, danger, swell, puzzle).
@export var stems: Array[AudioStream] = []
@export var menu_stem: AudioStream
@export var sting: AudioStream
@export var bus: StringName = &"Music"

@export_group("Fades")
## Volume (0-1) a layer moves per real second toward its target.
@export var fade_speed: float = 1.2
## Under this share of max HP the danger layer plays and the low-pass closes a little.
@export_range(0.0, 1.0) var low_share: float = 0.3
## Low-pass while calm; it opens toward 20 kHz as heat rises (crescendo).
@export var calm_cutoff: float = 4500.0
@export var near_death_cutoff: float = 2500.0
@export var pause_cutoff: float = 700.0
@export var sting_volume_db: float = 0.0

## Heat the mix hears now (0-1).
var heat: float:
	get:
		return heat_rules.value
var boss: bool = false
var low_health: bool = false
var dead: bool = false
## Current volume (0-1) per layer and &"menu".
var volumes: Dictionary = {}
## Enemies fighting the player now (EngagedEnemies).
var engaged: EngagedEnemies

var _phase: int = GameState.Phase.PLAYING
var _puzzle_hooks: int = 0
var _talks: int = 0
var _game: AudioStreamPlayer
var _sync: AudioStreamSynchronized
var _menu: AudioStreamPlayer
var _sting: AudioStreamPlayer
var _cutoff: float = 20000.0
var _bus_index: int = -1
var _duck_db: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # keeps fading while the game is paused
	_bus_index = AudioServer.get_bus_index(bus)
	_build_players()
	engaged = EngagedEnemies.new()
	engaged.name = "EngagedEnemies"
	add_child(engaged)
	engaged.count_changed.connect(func(n: int) -> void: heat_rules.engaged = n)
	_phase = GameState.current
	for layer in volumes:
		volumes[layer] = target_volumes()[layer]  # start at the right mix, no fade-in
	_apply()
	GameState.state_changed.connect(_on_state_changed)
	Events.hit_landed.connect(_on_hit_landed)
	Events.player_health_changed.connect(_on_health_changed)
	Events.player_died.connect(func() -> void: dead = true)
	Events.player_respawned.connect(func(_p: Vector3) -> void: dead = false)
	Events.takedown_started.connect(func(_n: String) -> void: heat_rules.add(0.0, heat_rules.takedown))
	Events.takedown_impact.connect(_on_takedown_impact)
	Events.dialogue_started.connect(func(_id: StringName) -> void: _talks += 1)
	Events.dialogue_finished.connect(func(_id: StringName) -> void: _talks = maxi(_talks - 1, 0))


## The boss fight (9.3) keeps the music at full heat until it is over.
func set_boss(on: bool) -> void:
	boss = on


## A puzzle area or terminal: calm puzzle music while nobody fights the player. Calls nest.
func set_puzzle(on: bool) -> void:
	_puzzle_hooks = maxi(_puzzle_hooks + (1 if on else -1), 0)


## True while a talk or puzzle is on and no enemy is fighting the player (fights win).
func is_puzzle() -> bool:
	return (_talks > 0 or _puzzle_hooks > 0) and heat_rules.engaged == 0


## Pulls the whole game mix down by `db` and lets it come back over `seconds` (big hits).
func duck(db: float, seconds: float) -> void:
	_duck_db = minf(_duck_db, -absf(db))
	var tween := create_tween().set_ignore_time_scale()
	tween.tween_property(self, "_duck_db", 0.0, seconds)


func target_volumes() -> Dictionary:
	return mix.targets(_phase, heat, low_health, dead, heat_rules.swell(), is_puzzle())


func _process(delta: float) -> void:
	var real := delta / Engine.time_scale if Engine.time_scale > 0.0 else delta
	heat_rules.step(real, _phase == GameState.Phase.PAUSED, boss)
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


## Volumes -> the stream (dB per layer), the menu player, the duck and the bus low-pass.
func _apply() -> void:
	for i in _sync.stream_count:
		_sync.set_sync_stream_volume(i, linear_to_db(maxf(volumes[MusicMix.LAYERS[i]], 0.0001)))
	_game.volume_db = _duck_db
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
	if _phase != GameState.Phase.PLAYING:
		return 20000.0
	return calm_cutoff * pow(20000.0 / calm_cutoff, heat)  # opens with the crescendo


func _on_state_changed(_previous: int, current: int) -> void:
	_phase = current
	if _previous == GameState.Phase.GAME_OVER:  # restart sends no player_respawned
		dead = false
	if current == GameState.Phase.MENU:  # a new run starts calm
		heat_rules.reset()
		engaged.reset()
		boss = false
		low_health = false
		dead = false
		_talks = 0
		_puzzle_hooks = 0


func _on_hit_landed(_hitbox: Hitbox, _hurtbox: Hurtbox, killed: bool) -> void:
	heat_rules.add(heat_rules.per_kill if killed else heat_rules.per_hit)


func _on_health_changed(current_hp: int, max_hp: int) -> void:
	low_health = current_hp > 0 and max_hp > 0 and float(current_hp) / max_hp < low_share


func _on_takedown_impact(_position: Vector3, _strength: float, final: bool) -> void:
	if final:
		heat_rules.add(0.0, 1.0)
		if DisplayServer.get_name() != "headless":
			_sting.play()
