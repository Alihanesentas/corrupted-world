extends AudioStreamPlayer
## Three mono cues for mains noise, data pulses or accelerating fan blades.

@export var sample_rate: int = 22050
@export var level_db: float = -12.0
var clips: Array[AudioStreamWAV] = []


func _ready() -> void:
	volume_db = level_db
	for i in 3:
		clips.append(_synthesize(i))


func start_clip(index: int, fraction: float, seconds: float) -> void:
	stream = clips[index]
	pitch_scale = 3.0 / seconds
	play(fraction * 3.0)


func _synthesize(index: int) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 731 + index
	var samples := PackedByteArray()
	var count := 3 * sample_rate
	samples.resize(count * 2)
	var air := 0.0
	var crackle := 0.0
	var phase := 0.0
	for i in count:
		var t := float(i) / sample_rate
		var u := t / 3.0
		var value := 0.0
		match index:
			0:
				value = 0.23 * sin(TAU * 60 * t) + 0.12 * sin(TAU * 120 * t)
				if u > 0.72 and rng.randf() < 0.0015:
					crackle = 0.57
				value += crackle * rng.randf_range(-1, 1)
				crackle *= 0.984
			1:
				var beat := fmod(t, 0.25)
				var hz := 530.0 + 85.0 * (int(t * 4) % 4) + 240.0 * u
				var env := smoothstep(0, 0.005, beat) * (1.0 - smoothstep(0.025, 0.095, beat))
				value = 0.26 * sin(TAU * hz * beat) * env
			2:
				air = lerpf(air, rng.randf_range(-1, 1), 0.08 + u * 0.13)
				phase += TAU * (42 + 116 * u) / sample_rate
				value = (air * 0.56 + 0.21 * sin(phase) + 0.1 * sin(2 * phase)) * (0.18 + u)
		var fade := smoothstep(0, 0.03, minf(t, 3.0 - t))
		samples.encode_s16(i * 2, int(clampf(value, -1, 1) * fade * 32767))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sample_rate
	wav.data = samples
	return wav
