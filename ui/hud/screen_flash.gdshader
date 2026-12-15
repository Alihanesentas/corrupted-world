shader_type canvas_item;
// Takedown screen hit (4.14): red vignette plus torn horizontal bands that
// flicker. Draws its own pixels only (no screen read), so it costs nothing
// next to the ASCII pass.

uniform float amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 tint : source_color = vec4(0.9, 0.04, 0.12, 1.0);
uniform float bands = 28.0;

float hash(float n) {
	return fract(sin(n) * 43758.5453);
}

void fragment() {
	float frame = floor(TIME * 30.0);
	float row = floor(UV.y * bands);
	float lit = step(0.8, hash(row * 13.1 + frame));
	float start = hash(row + frame * 7.0);
	float band = lit * step(start, UV.x) * step(UV.x, start + 0.5);
	float vignette = smoothstep(0.3, 0.8, length(UV - 0.5));
	COLOR = vec4(tint.rgb, amount * clamp(0.55 * vignette + 0.4 * band + 0.12, 0.0, 1.0));
}
