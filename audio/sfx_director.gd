extends Node
## Sound effects (4.10, 5.9, 10.3), the `Sfx` autoload. Plays the one-shots in audio/sfx/
## (made by tools/make_sfx.gd) through small pools of players on the SFX bus: 2D for the
## player's own sounds, 3D for sounds in the world. `name` picks a random variant
## (name_1, name_2...). A voice cap per sound and a small random pitch keep a crowd from
## turning to mush. Its helpers hook the game at runtime, no scene is edited:
## PlayerSounds (swings, dodge, steps), EnemySounds (calls, bites, idles), Ambience
## (region drones). Hits, kills, hurt, blasts and takedowns are heard here from Events.

## Played so far, newest last (tests and the debug view read it).
signal played(sound: StringName, position: Variant)

@export var folder: String = "res://audio/sfx/"
@export var bus: StringName = &"SFX"
@export var pool_2d: int = 8
@export var pool_3d: int = 24
## Most copies of one sound playing at once.
@export var max_voices: int = 3
## Random pitch spread (0.08 = +-8 %).
@export var pitch_jitter: float = 0.08
## 3D sounds: full volume up to unit_size metres, silent past max_distance.
@export var unit_size: float = 6.0
@export var max_distance: float = 45.0

@export_group("Mix")
@export var hit_db: float = -4.0
@export var kill_db: float = -2.0
@export var hurt_db: float = -3.0
@export var boom_db: float = 0.0
@export var slash_db: float = -3.0
## How far big moments pull the music down, and for how long (sidechain-like).
@export var duck_db: float = 5.0
@export var duck_seconds: float = 0.35

## sound -> variant streams, filled on first use.
var _bank: Dictionary = {}
## sound -> real-time msec when each playing copy ends (the voice cap).
var _busy: Dictionary = {}
var _players_2d: Array[AudioStreamPlayer] = []
var _players_3d: Array[AudioStreamPlayer3D] = []
var _next_2d: int = 0
var _next_3d: int = 0
var _silent: bool = DisplayServer.get_name() == "headless"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in pool_2d:
		var p := AudioStreamPlayer.new()
		p.bus = bus
		add_child(p)
		_players_2d.append(p)
	for i in pool_3d:
		var p := AudioStreamPlayer3D.new()
		p.bus = bus
		p.unit_size = unit_size
		p.max_distance = max_distance
		add_child(p)
		_players_3d.append(p)
	for helper: Script in [PlayerSounds, EnemySounds, Ambience]:
		var node: Node = helper.new()
		node.name = helper.get_global_name()
		add_child(node)
	Events.hit_landed.connect(_on_hit_landed)
	Events.takedown_impact.connect(_on_takedown_impact)
	if Events.has_signal(&"explosion_happened"):  # comes with the combat chaos PR (#64)
		Events.connect(&"explosion_happened", _on_explosion)


## Plays a variant of `sound`: at `position` in the world (Vector3) or flat (null).
## Returns false when it does not exist or its voice cap is full.
func play(sound: StringName, position: Variant = null, volume_db: float = 0.0) -> bool:
	var stream := _pick(sound)
	if stream == null or not _claim(sound, stream.get_length()):
		return false
	played.emit(sound, position)
	if _silent:
		return true  # headless: the dummy driver would never free the playback
	var pitch := 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	if position is Vector3:
		var p := _players_3d[_next_3d]
		_next_3d = (_next_3d + 1) % _players_3d.size()
		p.global_position = position
		_start(p, stream, volume_db, pitch)
	else:
		var p := _players_2d[_next_2d]
		_next_2d = (_next_2d + 1) % _players_2d.size()
		_start(p, stream, volume_db, pitch)
	return true


## All variants of `sound` (name or name_1, name_2...), loaded once.
func variants(sound: StringName) -> Array[AudioStream]:
	if not _bank.has(sound):
		var found: Array[AudioStream] = []
		var single := folder + String(sound) + ".ogg"
		if ResourceLoader.exists(single):
			found.append(load(single))
		var i := 1
		while ResourceLoader.exists(folder + "%s_%d.ogg" % [sound, i]):
			found.append(load(folder + "%s_%d.ogg" % [sound, i]))
			i += 1
		_bank[sound] = found
	return _bank[sound]


## How many copies of `sound` are playing now.
func voices(sound: StringName) -> int:
	var now := Time.get_ticks_msec()
	var ends: Array = _busy.get(sound, [])
	return ends.filter(func(end: int) -> bool: return end > now).size()


func _pick(sound: StringName) -> AudioStream:
	var list := variants(sound)
	return list.pick_random() if not list.is_empty() else null


func _claim(sound: StringName, seconds: float) -> bool:
	var now := Time.get_ticks_msec()
	var ends: Array = _busy.get(sound, []).filter(func(end: int) -> bool: return end > now)
	if ends.size() >= max_voices:
		return false
	ends.append(now + int(seconds * 1000.0))
	_busy[sound] = ends
	return true


func _start(player: Node, stream: AudioStream, volume_db: float, pitch: float) -> void:
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = pitch
	player.play()


func _duck_music() -> void:
	var music := get_node_or_null(^"/root/Music")
	if music and music.has_method(&"duck"):
		music.duck(duck_db, duck_seconds)


func _on_hit_landed(_hitbox: Hitbox, hurtbox: Hurtbox, killed: bool) -> void:
	var body := hurtbox.owner as Node
	if body == null:
		return
	if body.is_in_group(&"player"):
		play(&"hurt", null, hurt_db)
		return
	play(&"hit", hurtbox.global_position, hit_db)
	if killed:
		play(&"kill", hurtbox.global_position, kill_db)
		_duck_music()


func _on_explosion(position: Vector3, _size: float) -> void:
	play(&"boom", position, boom_db)
	_duck_music()


func _on_takedown_impact(position: Vector3, _strength: float, final: bool) -> void:
	play(&"slash", position, slash_db)
	if final:
		play(&"kill", position, kill_db)
		_duck_music()
