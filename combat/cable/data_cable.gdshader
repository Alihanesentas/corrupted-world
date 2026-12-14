shader_type spatial;
// Data cable look: a colour ramp from the hand (UV.y = 0) to the tip (UV.y = 1),
// bright data pulses running toward the tip, and a whole-cable glow that the
// CableMesh raises while the cable moves fast (instance uniform `glow`).

uniform vec3 hand_color : source_color = vec3(0.05, 0.35, 0.45);
uniform vec3 tip_color : source_color = vec3(0.35, 0.95, 1.0);
uniform vec3 pulse_color : source_color = vec3(0.85, 1.0, 1.0);
uniform float emission_strength = 1.6;
// Pulses per metre-ish of UV and how fast they run toward the tip.
uniform float pulse_count = 5.0;
uniform float pulse_speed = 1.4;
// Share of each pulse period that is lit (thin bands).
uniform float pulse_width : hint_range(0.02, 0.5) = 0.12;
uniform float glow_boost = 2.5;

instance uniform float glow : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	float along = UV.y;
	vec3 color = mix(hand_color, tip_color, along);
	// Saw wave moving toward the tip; lit where it is near 0.
	float phase = fract(along * pulse_count - TIME * pulse_speed * (1.0 + glow * 2.0));
	float pulse = smoothstep(pulse_width, 0.0, phase);
	color = mix(color, pulse_color, pulse * 0.8);
	ALBEDO = color * 0.4;
	EMISSION = color * emission_strength * (1.0 + glow * glow_boost);
	ROUGHNESS = 0.5;
}
