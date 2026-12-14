class_name NoiseEmitter
extends Node3D
## Makes sounds enemies can hear: sends Events.noise_emitted from where this node is.
## One-shot sounds (hit, landing, door) call emit_noise(); steady sounds (running) use
## start_repeating() and stop_repeating(). Put it on the actor, e.g. at its feet.

## Off: no sound at all, neither one-shot nor repeating.
@export var enabled: bool = true
## Radius in metres used when a call gives none.
@export_range(0.0, 50.0, 0.1, "or_greater") var radius: float = 5.0
## Seconds between two sounds while repeating.
@export_range(0.05, 5.0, 0.01, "or_greater") var repeat_interval: float = 0.4
## Start repeating as soon as the scene starts.
@export var repeat_on_start: bool = false
## Who made the sound (the signal's source argument). Empty: the parent.
@export var source: Node3D

@export_group("Debug")
## Draw each sound's radius on the floor for a moment (debug builds only).
@export var debug_draw: bool = false
## Seconds the drawn ring takes to fade out.
@export_range(0.05, 3.0, 0.05) var debug_draw_time: float = 0.4

const _RING_WIDTH := 0.06
const _RING_LIFT := 0.05
const _RING_COLOR := Color(1.0, 0.85, 0.2, 0.8)

var _repeating := false
var _repeat_radius := 0.0
var _time_to_next := 0.0


func _ready() -> void:
	if source == null:
		source = get_parent() as Node3D
	set_physics_process(false)
	if repeat_on_start:
		start_repeating()


## One sound now. A negative radius_override means "use radius"; zero means silence.
func emit_noise(radius_override: float = -1.0) -> void:
	var r := radius if radius_override < 0.0 else radius_override
	if not enabled or r <= 0.0:
		return
	Events.noise_emitted.emit(global_position, r, source)
	if debug_draw and OS.is_debug_build():
		_draw_ring(r)


## Sounds now, then again every repeat_interval until stop_repeating().
## Calling it while repeating only changes the radius.
func start_repeating(radius_override: float = -1.0) -> void:
	_repeat_radius = radius if radius_override < 0.0 else radius_override
	if _repeating:
		return
	_repeating = true
	_time_to_next = repeat_interval
	set_physics_process(true)
	emit_noise(_repeat_radius)


func stop_repeating() -> void:
	_repeating = false
	set_physics_process(false)


func is_repeating() -> bool:
	return _repeating


func _physics_process(delta: float) -> void:
	_time_to_next -= delta
	if _time_to_next <= 0.0:
		_time_to_next += repeat_interval
		emit_noise(_repeat_radius)


## A flat ring of the sound's radius that fades out, so the radius can be seen in play.
func _draw_ring(r: float) -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = _RING_COLOR
	var mesh := TorusMesh.new()
	mesh.inner_radius = maxf(r - _RING_WIDTH, 0.0)
	mesh.outer_radius = r
	mesh.rings = 48
	mesh.ring_segments = 4
	mesh.material = mat
	var ring := MeshInstance3D.new()
	ring.mesh = mesh
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Stays where the sound was made, even if the actor walks on.
	ring.top_level = true
	add_child(ring)
	ring.global_position = global_position + Vector3(0.0, _RING_LIFT, 0.0)
	var tween := ring.create_tween()
	tween.tween_property(mat, "albedo_color:a", 0.0, debug_draw_time)
	tween.tween_callback(ring.queue_free)
