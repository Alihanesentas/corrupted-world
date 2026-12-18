// The glass in front of the repair panel's screen: scan lines, darker edges, a slow rolling
// band, a diagonal glare and rounded screen corners. Drawn on a rect over the text, so it
// only darkens or lightens what is under it; the corners take the bezel's recess colour.
shader_type canvas_item;

// Pixels from one scan line to the next, and how dark a line is.
uniform float scan_spacing = 3.0;
uniform float scan_strength : hint_range(0.0, 1.0) = 0.22;
// How dark the edges get.
uniform float vignette : hint_range(0.0, 1.0) = 0.5;
// Brightness of the diagonal glare and of the rolling band, and the band's speed.
uniform float glare : hint_range(0.0, 0.5) = 0.07;
uniform float band : hint_range(0.0, 0.2) = 0.035;
uniform float band_speed = 0.15;
// Rounded screen corners in pixels, painted in the recess colour.
uniform float corner_radius = 8.0;
uniform vec4 corner_color : source_color = vec4(0.02, 0.025, 0.022, 1.0);

void fragment() {
	vec2 size = 1.0 / max(fwidth(UV), vec2(1e-5));

	// Darkening: scan lines, then the vignette on top.
	float line = step(mod(FRAGCOORD.y, scan_spacing), 1.0) * scan_strength;
	vec2 c = (UV - 0.5) * vec2(1.0, 1.15);
	float edge = smoothstep(0.32, 0.78, length(c)) * vignette;
	float dark = 1.0 - (1.0 - line) * (1.0 - edge);

	// Light: a soft diagonal streak top-left and a faint band rolling down.
	float streak = smoothstep(0.22, 0.0, abs(UV.x * 0.55 + UV.y - 0.38)) * (1.0 - UV.y) * glare;
	float roll = exp(-pow((fract(TIME * band_speed) - UV.y) * 14.0, 2.0)) * band;
	float light = streak + roll;

	vec4 glass = vec4(vec3(light / max(dark + light, 1e-4)), clamp(dark + light, 0.0, 1.0));

	// Outside the rounded screen: the recess.
	vec2 q = abs(UV * size - size * 0.5) - (size * 0.5 - corner_radius);
	float d = length(max(q, vec2(0.0))) - corner_radius;
	COLOR = mix(glass, corner_color, smoothstep(-0.5, 0.5, d));
}
