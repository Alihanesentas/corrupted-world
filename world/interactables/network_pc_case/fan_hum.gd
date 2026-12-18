extends AudioStreamPlayer3D
## Loop a soft motor tone with filtered airflow, attenuated from the player.

@export var near_db: float = -17.0
@export var audible_range: float = 12.0
@export var rate: int = 22050
var listener: Node3D


func _ready() -> void:
	bus = &"SFX"
	# The camera is high above the player. Keep stereo positioning but use player distance.
	attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	volume_db = -80.0
	stream = _motor()
	set_process(false)
	var repair := get_node("../Repair") as RepairTerminal
	repair.repaired.connect(_start)


func _start() -> void:
	listener = get_tree().get_first_node_in_group(&"player") as Node3D
	set_process(true)


func _process(delta: float) -> void:
	if not is_instance_valid(listener):
		volume_db = -80.0
		return
	var distance := global_position.distance_to(listener.global_position)
	var gain := 1.0 - smoothstep(1.5, audible_range, distance)
	var target := near_db + linear_to_db(maxf(gain, 0.0001))
	volume_db = move_toward(volume_db, maxf(-80.0, target), delta * 84.0)


func _motor() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 341
	var bytes := PackedByteArray()
	bytes.resize(rate * 2)
	var air := 0.0
	for i in rate:
		var phase := TAU * i / rate
		air = lerpf(air, rng.randf_range(-1.0, 1.0), 0.075)
		var motor := 0.29 * sin(phase * 87) + 0.13 * sin(phase * 174) + 0.05 * sin(phase * 261)
		var fade := smoothstep(0.0, 0.025, minf(phase, TAU - phase))
		bytes.encode_s16(i * 2, int((motor + 0.32 * air * fade) * 32767.0))
	var sound := AudioStreamWAV.new()
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate = rate
	sound.data = bytes
	sound.loop_mode = AudioStreamWAV.LOOP_FORWARD
	sound.loop_end = rate
	return sound
