class_name Ping
extends SkillEffect
## Ping (7.3, Network): a pulse around the player. Every enemy inside `radius` takes
## skill.attack's damage (1, not scaled by Power) and so plays its own hit reaction
## (the stagger), then glows `glow_color` for glow_time so it stands out in a crowd.
## Perception is not touched: being pinged does not tell an enemy where the player is,
## only the hit itself does what any hit does.
## The radius lives in the Hitbox's sphere and the ring's end size (both 6 m).

## How long the hitbox stays on (game seconds); enemies inside in this window are hit.
@export var active_time: float = 0.12
@export var glow_color: Color = Color(0.3, 0.85, 1.0, 0.9)
@export var glow_time: float = 3.0
@export var radius: float = 6.0
## Seconds the ring takes to grow to `radius` and fade.
@export var ring_time: float = 0.35

@onready var _hitbox: Hitbox = $Hitbox
@onready var _ring: MeshInstance3D = $Ring


func _ready() -> void:
	_ring.visible = false
	Events.hit_landed.connect(_on_hit_landed)


func run() -> void:
	load_attack(_hitbox, false)
	pulse(_hitbox, active_time)
	_show_ring()


## Glows what this pulse hit. Connected after CombatChaos (the player's skills enter the
## tree later), so this longer glow is the one left on the shared overlay.
func _on_hit_landed(hitbox: Hitbox, hurtbox: Hurtbox, _killed: bool) -> void:
	if hitbox != _hitbox:
		return
	var body := hurtbox.owner as Node3D
	if body == null:
		return
	var target := body.get_node_or_null(^"TakedownTarget") as TakedownTarget
	var model: Node3D = target.visual if target and target.visual else body
	HitFlash.flash(model, glow_color, glow_time)


func _show_ring() -> void:
	_ring.visible = true
	_ring.scale = Vector3.ONE * 0.1
	var material := _ring.material_override as StandardMaterial3D
	var tween := create_tween()
	tween.tween_property(_ring, "scale", Vector3.ONE * radius, ring_time) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	if material:
		tween.parallel().tween_property(material, "albedo_color:a", 0.0, ring_time).from(1.0)
	tween.tween_callback(_ring.hide)
