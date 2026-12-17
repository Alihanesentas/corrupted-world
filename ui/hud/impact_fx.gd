class_name ImpactFx
extends ColorRect
## Screen kicks for big moments (x, 17 Dec 2026: "more screen effects"). Each moment sets a
## peak for the shader's chroma, blur, glitch and flash, and each one falls back to 0 on
## its own (real time, so slow motion does not stretch it). Hidden when all are 0.
## Sits first under the HUD root, so only the game picture bends, not the HUD text.

## One moment's peaks: [chroma, blur, glitch, flash].
## The player's hit on an enemy.
@export var enemy_hit: Vector4 = Vector4(0.25, 0.0, 0.12, 0.0)
@export var enemy_kill: Vector4 = Vector4(0.6, 0.35, 0.3, 0.0)
@export var player_hurt: Vector4 = Vector4(0.9, 0.15, 0.7, 0.0)
@export var explosion: Vector4 = Vector4(0.7, 0.7, 0.35, 0.3)
@export var takedown_blow: Vector4 = Vector4(0.4, 0.3, 0.2, 0.0)
@export var takedown_kill: Vector4 = Vector4(1.0, 0.9, 0.5, 0.45)
## Explosions within this distance of the camera kick fully, fading to nothing at far
## (the camera sits about 15 m from the player).
@export var explosion_near: float = 20.0
@export var explosion_far: float = 40.0
## Real seconds each value takes to fall from its peak to 0.
@export var fade_seconds: float = 0.35

const PARAMS: Array[StringName] = [&"chroma", &"blur", &"glitch", &"flash"]

var _material: ShaderMaterial
var _values := Vector4.ZERO
var _tween: Tween


func _ready() -> void:
	_material = material as ShaderMaterial
	_apply()
	Events.hit_landed.connect(_on_hit_landed)
	Events.explosion_happened.connect(_on_explosion)
	Events.takedown_impact.connect(_on_takedown_impact)


## Raises the values to at least `peaks` and lets them fall back.
func kick(peaks: Vector4) -> void:
	for i in 4:
		_values[i] = maxf(_values[i], peaks[i])
	_apply()  # show the peak this frame; the tween starts on the next one
	if _tween:
		_tween.kill()
	_tween = create_tween().set_ignore_time_scale()
	_tween.tween_method(_fade_from.bind(_values), 1.0, 0.0, fade_seconds) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _on_hit_landed(_hitbox: Hitbox, hurtbox: Hurtbox, killed: bool) -> void:
	var body := hurtbox.owner as Node
	if body == null:
		return
	if body.is_in_group(&"player"):
		kick(player_hurt)
	elif body.is_in_group(&"enemy"):
		kick(enemy_kill if killed else enemy_hit)


func _on_explosion(position: Vector3, size: float) -> void:
	var camera := get_viewport().get_camera_3d()
	var weight := 1.0
	if camera:
		var distance := camera.global_position.distance_to(position)
		weight = 1.0 - clampf((distance - explosion_near) / (explosion_far - explosion_near), 0.0, 1.0)
	kick(explosion * weight * clampf(size, 0.5, 1.5))


func _on_takedown_impact(_position: Vector3, _strength: float, final: bool) -> void:
	kick(takedown_kill if final else takedown_blow)


func _fade_from(share: float, start: Vector4) -> void:
	_values = start * share
	_apply()


func _apply() -> void:
	for i in 4:
		_material.set_shader_parameter(PARAMS[i], _values[i])
	visible = _values.length_squared() > 0.000001
