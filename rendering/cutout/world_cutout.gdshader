shader_type spatial;
// Plain world surface (albedo, roughness, emission) that opens a hole around
// the player when it stands between the camera and the player (4.2).
// The camera rig sets the two global uniforms every frame (project.godot,
// [shader_globals]). Pixels near the player on screen AND clearly nearer to
// the camera than the player are dropped with a dither, so the edge is soft.

uniform vec3 albedo_color : source_color = vec3(0.3);
uniform float roughness_value : hint_range(0.0, 1.0) = 0.85;
uniform vec3 emission_color : source_color = vec3(0.0);
uniform float emission_energy = 0.0;
// Only surfaces at least this many metres in front of the player are cut,
// so the floor around the player's feet stays.
uniform float cutout_margin = 1.0;

global uniform vec3 cutout_center;
global uniform float cutout_radius;


void fragment() {
	ALBEDO = albedo_color;
	ROUGHNESS = roughness_value;
	EMISSION = emission_color * emission_energy;

	// Skip shadow passes (orthographic light camera), or walls would lose their shadows.
	bool perspective = PROJECTION_MATRIX[3][3] < 0.5;
	if (perspective && cutout_radius > 0.0) {
		vec3 player_view = (VIEW_MATRIX * vec4(cutout_center, 1.0)).xyz;
		float player_depth = -player_view.z;
		float depth = -VERTEX.z;
		if (depth < player_depth - cutout_margin) {
			// Compare directions from the camera, so the hole has the same size on screen
			// whatever the zoom: radius in metres at the player's distance.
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
