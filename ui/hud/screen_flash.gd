class_name ScreenFlash
extends ColorRect
## Red screen hit: takedown blows (4.14) and the player getting hurt, plus a heartbeat
## pulse while the player is close to death (x, 16 Dec 2026). The shown amount is the
## larger of the flash and the pulse. Real time, so slow motion does not stretch it.

@export var blow_amount: float = 0.35
@export var blow_seconds: float = 0.2
@export var kill_amount: float = 1.0
@export var kill_seconds: float = 0.7

@export_group("Player hurt")
## Flash for a hit that takes `hurt_full_share` of the max HP or more; smaller hits scale down.
@export var hurt_amount: float = 0.9
@export var hurt_seconds: float = 0.45
@export var hurt_min_amount: float = 0.35
@export_range(0.05, 1.0) var hurt_full_share: float = 0.25

@export_group("Low health")
## Below this share of max HP the screen beats.
@export_range(0.0, 1.0) var low_share: float = 0.3
## Pulse strength at low_share and at 1 HP.
@export var low_amount_min: float = 0.25
@export var low_amount_max: float = 0.6
## Seconds per heartbeat (two beats: lub-dub).
@export var beat_seconds: float = 0.9

var _material: ShaderMaterial
var _tween: Tween
var _beat: Tween
var _flash: float = 0.0
var _pulse: float = 0.0
var _last_hp: int = -1
var _low_peak: float = 0.0


func _ready() -> void:
	_material = material as ShaderMaterial
	_apply()
	Events.takedown_impact.connect(_on_takedown_impact)
	Events.player_damaged.connect(_on_player_damaged)
	Events.player_health_changed.connect(_on_health_changed)
	Events.player_respawned.connect(func(_p: Vector3) -> void: _set_low(0.0))


func _on_takedown_impact(_position: Vector3, _strength: float, final: bool) -> void:
	_play_flash(kill_amount if final else blow_amount, kill_seconds if final else blow_seconds)


func _on_player_damaged(current_hp: int, max_hp: int) -> void:
	var lost: float = (_last_hp - current_hp) if _last_hp >= 0 else max_hp * hurt_full_share
	var share := clampf(lost / (max_hp * hurt_full_share), 0.0, 1.0)
	_play_flash(lerpf(hurt_min_amount, hurt_amount, share), hurt_seconds)
	# player_health_changed follows right after and starts or stops the heartbeat.


func _on_health_changed(current_hp: int, max_hp: int) -> void:
	_last_hp = current_hp
	var share := float(current_hp) / max_hp if max_hp > 0 else 1.0
	if current_hp <= 0 or share >= low_share:
		_set_low(0.0)
	else:
		_set_low(lerpf(low_amount_max, low_amount_min, share / low_share))


func _play_flash(peak: float, seconds: float) -> void:
	if _tween:
		_tween.kill()
	var start := maxf(peak, _flash)
	_set_flash(start)  # shown on the hit frame itself, not one frame later when the tween starts
	_tween = create_tween().set_ignore_time_scale()
	_tween.tween_method(_set_flash, start, 0.0, seconds)


## Starts, changes or stops the heartbeat loop.
func _set_low(peak: float) -> void:
	if is_equal_approx(peak, _low_peak):
		return
	_low_peak = peak
	if _beat:
		_beat.kill()
		_beat = null
	_set_pulse(0.0)
	if peak <= 0.0:
		return
	var step := beat_seconds / 6.0
	_beat = create_tween().set_ignore_time_scale().set_loops()
	_beat.tween_method(_set_pulse, 0.0, peak, step)
	_beat.tween_method(_set_pulse, peak, peak * 0.3, step)
	_beat.tween_method(_set_pulse, peak * 0.3, peak * 0.8, step)
	_beat.tween_method(_set_pulse, peak * 0.8, 0.0, step * 1.5)
	_beat.tween_interval(step * 1.5)


func _set_flash(value: float) -> void:
	_flash = value
	_apply()


func _set_pulse(value: float) -> void:
	_pulse = value
	_apply()


func _apply() -> void:
	var value := maxf(_flash, _pulse)
	_material.set_shader_parameter(&"amount", value)
	visible = value > 0.001
