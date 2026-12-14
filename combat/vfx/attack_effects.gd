class_name AttackEffects
extends Node
## Spawns a hit's own effect (AttackData.effect, e.g. a shockwave ring) at the
## attacker's feet each time the hitbox switches on: once for a normal hit,
## once per pulse for a multi-hit spin. Effects live in the level.

@export var combat: PlayerCombat
@export var body: Node3D

var _attack: AttackData = null
var _t: float = 0.0
var _spawned: int = 0


func _ready() -> void:
	combat.attack_started.connect(_on_attack_started)


func _on_attack_started(attack: AttackData) -> void:
	_attack = attack if attack.effect != null else null
	_t = 0.0
	_spawned = 0


func _physics_process(delta: float) -> void:
	if _attack == null or combat.current != _attack:
		return
	_t += delta * combat.time_scale
	var pulse := (_attack.active_end - _attack.active_start) / _attack.hits
	while _spawned < _attack.hits and _t >= _attack.active_start + pulse * _spawned:
		_spawn()
		_spawned += 1


func _spawn() -> void:
	var effect := _attack.effect.instantiate() as Node3D
	if effect is Shockwave:
		(effect as Shockwave).color = _attack.effect_color
	var scene := get_tree().current_scene
	(scene if scene else get_tree().root).add_child(effect)
	effect.global_position = body.global_position + Vector3.UP * 0.1
