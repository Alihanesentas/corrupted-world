shader_type canvas_item;
// Impact screen (x, 17 Dec 2026): bends the finished picture (3D + ASCII) on big moments.
// chroma: RGB split away from the centre. blur: zoom blur toward the centre.
// glitch: torn rows shifted sideways. flash: a white wash. All 0 = untouched (the node
// hides itself then, so the screen read costs nothing in calm play).

uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap;
uniform float chroma : hint_range(0.0, 1.0) = 0.0;
uniform float blur : hint_range(0.0, 1.0) = 0.0;
uniform float glitch : hint_range(0.0, 1.0) = 0.0;
uniform float flash : hint_range(0.0, 1.0) = 0.0;
// Largest RGB split and zoom blur length, as a share of the screen.
uniform float max_split = 0.012;
uniform float max_blur = 0.06;
uniform float rows = 36.0;

float hash(float n) {
	return fract(sin(n) * 43758.5453);
}

vec3 sample_split(vec2 uv, vec2 dir, float split) {
	return vec3(
		texture(screen, uv + dir * split).r,
		texture(screen, uv).g,
		texture(screen, uv - dir * split).b);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	// Torn rows: some rows slide sideways, new pattern every frame at 30 fps.
	float frame = floor(TIME * 30.0);
	float row = floor(uv.y * rows);
	float torn = step(1.0 - glitch * 0.5, hash(row * 7.3 + frame));
	uv.x += torn * (hash(row + frame * 3.1) - 0.5) * 0.08 * glitch;

	vec2 from_centre = uv - 0.5;
	vec2 dir = normalize(from_centre + 1e-5) * length(from_centre);
	float split = max_split * chroma;
	vec3 colour = vec3(0.0);
	// Zoom blur: average a few samples pulled toward the centre.
	const int TAPS = 6;
	for (int i = 0; i < TAPS; i++) {
		float k = float(i) / float(TAPS - 1);
		vec2 tap = uv - from_centre * max_blur * blur * k;
		colour += sample_split(tap, dir, split);
	}
	colour /= float(TAPS);
	colour = mix(colour, vec3(1.0), flash);
	COLOR = vec4(colour, 1.0);
}
