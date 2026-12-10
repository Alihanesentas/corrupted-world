shader_type canvas_item;
// Rough ASCII post-process (stage 1.12): splits the screen into cells, measures
// each cell's brightness, draws the glyph for that brightness and tints it with
// the cell's hue. `blend` mixes the normal image (0) with ASCII (1).
// Stage 2.2 replaces this with the full version.

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform sampler2D glyph_atlas : filter_linear;
uniform float cell_size : hint_range(4.0, 32.0) = 10.0;
uniform int glyph_count = 10;
uniform float blend : hint_range(0.0, 1.0) = 1.0;
// Lifts dim cells so dark but coloured areas still show their glyph.
uniform float brightness_boost : hint_range(0.5, 3.0) = 1.4;
// Brightens averaged glyphs: small cells make strokes thinner than a pixel.
uniform float glyph_gain : hint_range(1.0, 3.0) = 1.6;
// How much of the cell's hue the glyph keeps: 0 = black and white, 1 = full colour.
uniform float tint_saturation : hint_range(0.0, 1.0) = 0.35;

void fragment() {
	vec2 screen_size = 1.0 / SCREEN_PIXEL_SIZE;
	vec2 px = SCREEN_UV * screen_size;
	vec2 cell = floor(px / cell_size);
	vec2 cell_center = (cell + 0.5) * cell_size / screen_size;
	// Average of five sharp samples inside the cell. (Godot's screen texture
	// mipmaps are blurred, so a mip level would smear neighbouring cells in.)
	vec2 q = 0.25 * cell_size / screen_size;
	vec3 cell_col = (textureLod(screen_tex, cell_center, 0.0).rgb
		+ textureLod(screen_tex, cell_center + vec2(-q.x, -q.y), 0.0).rgb
		+ textureLod(screen_tex, cell_center + vec2(q.x, -q.y), 0.0).rgb
		+ textureLod(screen_tex, cell_center + vec2(-q.x, q.y), 0.0).rgb
		+ textureLod(screen_tex, cell_center + vec2(q.x, q.y), 0.0).rgb) / 5.0;
	float lum = dot(cell_col, vec3(0.299, 0.587, 0.114));
	float idx = min(floor(lum * float(glyph_count)), float(glyph_count - 1));
	vec2 local = fract(px / cell_size);
	// The atlas glyph (32 px) is shrunk to cell_size, so one screen pixel covers
	// several atlas pixels. A single sample would skip thin strokes (e.g. '.'), so
	// average a 3x3 grid across the pixel's footprint, kept inside the cell.
	float step_px = 1.0 / (3.0 * cell_size);
	float glyph = 0.0;
	for (int i = -1; i <= 1; i++) {
		for (int j = -1; j <= 1; j++) {
			vec2 l = clamp(local + vec2(float(i), float(j)) * step_px, 0.0, 0.999);
			glyph += texture(glyph_atlas, vec2((idx + l.x) / float(glyph_count), l.y)).r;
		}
	}
	glyph = min(glyph / 9.0 * glyph_gain, 1.0);
	float peak = max(cell_col.r, max(cell_col.g, cell_col.b));
	vec3 hue = cell_col / max(peak, 0.001);
	vec3 tint = mix(vec3(1.0), hue, tint_saturation);
	vec3 ascii = glyph * tint * min(1.0, lum * brightness_boost + 0.35);
	vec3 normal = texture(screen_tex, SCREEN_UV).rgb;
	COLOR = vec4(mix(normal, ascii, blend), 1.0);
}
