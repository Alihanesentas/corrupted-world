class_name KeyClick
extends Node
## Keyboard clicks made in code, no sound file: each click is a short high noise snap (the
## switch) over a quickly fading low sine (the cap hitting bottom). A few variants are built
## at start; play() picks one and shifts its pitch and volume a little, so no two presses
## sound the same. Space and Enter use deeper, longer variants. A small pool of players lets
## clicks overlap; stop_all() silences them at once.

## Bus to play on (the effects bus that already exists).
@export var bus: StringName = &"SFX"
@export_range(-40.0, 6.0, 0.5) var volume_db: float = -14.0
## Random pitch change per press (0.08 = up to 8 % up or down).
@export_range(0.0, 0.3, 0.01) var pitch_jitter: float = 0.08
## Random volume change per press, in dB either way.
@export_range(0.0, 6.0, 0.5) var volume_jitter: float = 2.0
## Different clicks built for normal keys and for the wide ones.
@export_range(1, 8) var variants: int = 4
## Players that can sound at the same time.
@export_range(1, 12) var voices: int = 6

@export_group("Sound")
@export var mix_rate: int = 22050
## Normal key: length (s), body tone (Hz), body fade (s), snap fade (s), snap loudness.
@export var key_length: float = 0.045
@export var key_body_hz: float = 380.0
@export var key_body_fade: float = 0.012
@export var key_snap_fade: float = 0.004
@export_range(0.0, 1.0, 0.05) var key_snap: float = 0.7
## Space and Enter: longer, lower, duller.
@export var wide_length: float = 0.07
@export var wide_body_hz: float = 165.0
@export var wide_body_fade: float = 0.022
@export var wide_snap_fade: float = 0.006
@export_range(0.0, 1.0, 0.05) var wide_snap: float = 0.45

const WIDE_KEYS: Array[String] = [" ", "\n"]

var _normal: Array[AudioStreamWAV] = []
var _wide: Array[AudioStreamWAV] = []
var _players: Array[AudioStreamPlayer] = []
var _next_voice: int = 0


func _ready() -> void:
	for i in variants:
		var spread := randf_range(0.9, 1.1)
		_normal.append(_build(key_length, key_body_hz * spread, key_body_fade, key_snap_fade, key_snap))
		_wide.append(_build(wide_length, wide_body_hz * spread, wide_body_fade, wide_snap_fade, wide_snap))
	for i in voices:
		var player := AudioStreamPlayer.new()
		player.bus = bus
		add_child(player)
		_players.append(player)


## One click for the key that typed `character`.
func play(character: String) -> void:
	var pool := _wide if WIDE_KEYS.has(character) else _normal
	var player := _players[_next_voice]
	_next_voice = (_next_voice + 1) % _players.size()
	player.stream = pool.pick_random()
	player.pitch_scale = randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter)
	player.volume_db = volume_db + randf_range(-volume_jitter, volume_jitter)
	player.play()


func stop_all() -> void:
	for player in _players:
		player.stop()


## A 16-bit mono click: high-passed noise snap plus a fading sine body, peak at 0.8.
func _build(length: float, body_hz: float, body_fade: float, snap_fade: float, snap: float) -> AudioStreamWAV:
	var count := int(length * mix_rate)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var last_noise := 0.0
	var peak := 0.0001
	for i in count:
		var t := float(i) / mix_rate
		var noise := randf_range(-1.0, 1.0)
		var bright := noise - last_noise  # cheap high-pass: keeps the snap sharp
		last_noise = noise
		var value := bright * 0.5 * snap * exp(-t / snap_fade)
		value += sin(TAU * body_hz * t) * exp(-t / body_fade)
		# A 2 ms fade-out so the end does not pop.
		value *= clampf((length - t) / 0.002, 0.0, 1.0)
		samples[i] = value
		peak = maxf(peak, absf(value))
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in count:
		data.encode_s16(i * 2, int(samples[i] / peak * 0.8 * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = mix_rate
	wav.stereo = false
	wav.data = data
	return wav
