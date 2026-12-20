shader_type spatial;
// Memory slab chips and warning LEDs share one clock, with a phase per copy.

uniform vec3 albedo_color : source_color;
uniform float roughness_value : hint_range(0.0, 1.0) = 0.46;
uniform vec3 emission_color : source_color;
uniform float emission_energy = 0.32;
uniform bool warning = false;
uniform vec2 chip_period = vec2(0.8, 1.3);
uniform float dark_fraction : hint_range(0.05, 0.95) = 0.3;
uniform float warning_period : hint_range(0.1, 5.0) = 1.2;
instance uniform float fault_amount = 1.0;
instance uniform float slab_phase = 0.0;

global uniform vec3 cutout_center;
global uniform float cutout_radius;
varying float brightness;

void vertex() {
	float id = float(INSTANCE_ID);
	brightness = 1.0;
	if (warning) {
		float wave = 0.5 + 0.5 * cos(TAU * (TIME / warning_period + id * 0.1));
		brightness = fault_amount * mix(0.015, 1.0, wave * wave);
	} else if (fault_amount > 0.0) {
		// Each chip slot has one period across all ten slabs. Three copies go dark in turn.
		float period = mix(chip_period.x, chip_period.y, mod(id * 7.0, 16.0) / 15.0);
		float phase = fract(TIME / period + id * 0.309 + slab_phase);
		float edge = abs(phase - 0.5) - dark_fraction * 0.5;
		brightness = mix(1.0, smoothstep(-0.015, 0.015, edge), fault_amount);
	}
}

void fragment() {
	ALBEDO = albedo_color * brightness;
	ROUGHNESS = roughness_value;
	SPECULAR = 0.5 * brightness;
	EMISSION = emission_color * emission_energy * brightness;

	// Keep the same player cutout as world_cutout.gdshader, including its shadow guard.
	if (PROJECTION_MATRIX[3][3] < 0.5 && cutout_radius > 0.0) {
		vec3 player_view = (VIEW_MATRIX * vec4(cutout_center, 1.0)).xyz;
		float player_depth = -player_view.z;
		float depth = -VERTEX.z;
		if (depth < player_depth - 1.0) {
			vec2 here = VERTEX.xy / depth;
			vec2 centre = player_view.xy / player_depth;
			float r = cutout_radius / player_depth;
			float cut = 1.0 - smoothstep(r * 0.6, r, length(here - centre));
			float noise = fract(sin(dot(floor(FRAGCOORD.xy), vec2(12.9898, 78.233))) * 43758.5453);
			if (noise < cut) {
				discard;
			}
		}
	}
}
