shader_type spatial;
// ASCII post-process with depth (stages 2.2 + 2.8). Drawn on a full-screen quad,
// so unlike the old canvas overlay it can read the depth buffer:
// - silhouettes: a cell whose neighbours are much farther away is an outline,
//   so models stand out from the floor even when both are equally dark;
// - depth fade: far cells get dimmer, near cells stay bright.
// Brightness picks the glyph, as before, after exposure and gamma lift darks.
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform sampler2D glyph_atlas : filter_linear;
// Atlas from tools/make_glyph_atlas.gd: one row per glyph set, dark -> bright.
// Rows and glyph counts are listed in glyph_atlas.txt.
uniform int atlas_columns = 10;
uniform int atlas_rows = 1;
// Set to draw (row) where no AsciiTag is in the mask.
uniform int glyph_row = 0;
// Mask view from ascii_mask.gd: r = style number / 256 of the asset in each pixel (0 = none).
uniform sampler2D ascii_mask : filter_nearest;
// One row per style number, written by ascii_twins.gd: (0) glyph set, brightness,
// depth fade, flags (1 outline, 2 gap); (1) colour rgb, colour mix; (2) bold.
uniform sampler2D style_table : filter_nearest;
// Off: every cell uses glyph_row and the global depth fade, as before 2.6.
uniform bool use_mask = true;
// Ink (0..1) of each glyph: x = glyph, y = atlas row, dark -> bright. Built from
// the atlas by ascii_post.gd, together with the glyph count of every row.
uniform sampler2D ink_table : filter_nearest;
uniform int glyph_counts[32];
// On: pick the glyph whose ink is closest to the cell's brightness.
// Off: split brightness into equal steps (the old way).
uniform bool match_ink = true;
uniform float blend : hint_range(0.0, 1.0) = 1.0;

group_uniforms cells;
// Rows of glyphs on screen when follow_zoom is off. Counting rows instead of
// pixels keeps the same density at any window size. The cell width follows the
// atlas cell shape (a monospace glyph is about half as wide as tall).
uniform float rows : hint_range(20.0, 200.0) = 80.0;
// Surface variation: glyphs whose ink is within this share of the brightest
// glyph's ink count as "the same brightness", and the surface point picks one
// of them by a hash of its world position. 0 = always the closest glyph.
uniform float variation : hint_range(0.0, 0.5) = 0.12;
// Size of the variation pattern on the surface, in cells.
uniform float variation_scale : hint_range(0.25, 8.0) = 1.0;
// Brightens averaged glyphs: small cells make strokes thinner than a pixel.
uniform float glyph_gain : hint_range(1.0, 3.0) = 2.2;

group_uniforms zoom;
// Written by camera_rig.gd every frame: the smoothed camera distance in metres.
global uniform float camera_distance;
// On: cells grow as the camera comes closer, so glyphs become readable (2.3).
uniform bool follow_zoom = true;
// Few big glyphs up close (crisp characters), many small ones far away
// (finer image). Past far_distance the rows stay at far_rows.
uniform float near_distance = 3.0;
uniform float far_distance = 28.0;
// Rows of glyphs on screen at near_distance and at far_distance.
uniform float near_rows : hint_range(16.0, 320.0) = 64.0;
uniform float far_rows : hint_range(16.0, 320.0) = 260.0;

group_uniforms brightness;
// Overall ASCII brightness before the glyph is picked.
uniform float exposure : hint_range(0.5, 4.0) = 1.35;
// Below 1 lifts dark models into brighter glyphs.
uniform float gamma : hint_range(0.3, 1.5) = 0.8;
// Levels: cells darker than black_point stay empty, white_point and up get the
// brightest glyph. This keeps empty space black so objects stand out.
uniform float black_point : hint_range(0.0, 1.0) = 0.06;
uniform float white_point : hint_range(0.0, 1.0) = 1.0;
// Dimmest a glyph is drawn, so dark cells still show their shape.
uniform float min_intensity : hint_range(0.0, 1.0) = 0.3;
// How much of the cell's hue the glyph keeps: 0 = black and white, 1 = full colour.
uniform float tint_saturation : hint_range(0.0, 1.0) = 0.8;

group_uniforms depth;
// Metres from the camera where fading starts and where it is full.
uniform float fade_start = 18.0;
uniform float fade_end = 60.0;
// How much far cells dim (0 = no fade). Tagged assets use their own value.
uniform float depth_fade : hint_range(0.0, 1.0) = 0.6;
// Relative depth jump to a neighbour that counts as an outline (0.05 = 5 %).
uniform float edge_threshold : hint_range(0.005, 0.5) = 0.05;
// Brightness an outline cell gets (1 = brightest glyph).
uniform float edge_strength : hint_range(0.0, 1.0) = 0.85;
// Brightness of the outline where a style with outline on meets another style
// behind it, so assets stand apart even when equally bright.
uniform float tag_edge_strength : hint_range(0.0, 1.0) = 0.9;
// How much a gap style (weapons) darkens the background cells right around it.
// 1 = empty cells. Cells of outlined styles (the hand, the body) are never darkened.
uniform float gap_strength : hint_range(0.0, 1.0) = 0.45;
// Silhouette cells take the glyph of the edge's direction on screen
// (- | / \ from atlas row edge_row), so shapes read from the characters.
uniform bool direction_glyphs = true;
uniform int edge_row = 20;

group_uniforms colour_depth;
// Three colour cues for depth, mixed into the glyph colour (0 strength = off).
// Distance: near glyphs stay saturated, far ones shift toward far_colour.
uniform vec3 far_colour : source_color = vec3(0.16, 0.3, 0.38);
uniform float distance_colour_strength : hint_range(0.0, 1.0) = 0.55;
uniform float distance_colour_start = 18.0;
uniform float distance_colour_end = 45.0;
// Near cells get this much extra saturation, far cells lose it.
uniform float near_saturation_boost : hint_range(0.0, 1.0) = 0.3;
// Shade ramp: dark glyphs lean to shadow_colour, bright ones to light_colour.
// Ramp and height colours change the hue only: their brightness is divided out.
uniform vec3 shadow_colour : source_color = vec3(0.25, 0.32, 0.62);
uniform vec3 light_colour : source_color = vec3(1.0, 0.94, 0.8);
uniform float shade_colour_strength : hint_range(0.0, 1.0) = 0.35;
// Height: surfaces near the floor are cooler and darker, raised ones lighter.
uniform vec3 low_colour : source_color = vec3(0.55, 0.62, 0.75);
uniform float height_low = 0.0;
uniform float height_high = 2.5;
uniform float height_colour_strength : hint_range(0.0, 1.0) = 0.3;
group_uniforms;


void vertex() {
	// Cover the whole screen whatever the camera does.
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}


vec3 view_position(vec2 uv, mat4 inv_proj) {
	float raw = texture(depth_tex, uv).r;
	vec4 view = inv_proj * vec4(uv * 2.0 - 1.0, raw, 1.0);
	return view.xyz / view.w;
}


float linear_depth(vec2 uv, mat4 inv_proj) {
	return -view_position(uv, inv_proj).z;
}


// The colour scaled to brightness 1, so multiplying by it changes the hue only.
vec3 hue_only(vec3 c) {
	return c / max(dot(c, vec3(0.2126, 0.7152, 0.0722)), 0.05);
}


// 0..1 from a world-space lattice point, the same every frame.
float hash3(vec3 p) {
	return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}


vec3 cell_colour(vec2 c_uv, vec2 q) {
	// Average of five sharp samples inside the cell.
	return (textureLod(screen_tex, c_uv, 0.0).rgb
		+ textureLod(screen_tex, c_uv + vec2(-q.x, -q.y), 0.0).rgb
		+ textureLod(screen_tex, c_uv + vec2(q.x, -q.y), 0.0).rgb
		+ textureLod(screen_tex, c_uv + vec2(-q.x, q.y), 0.0).rgb
		+ textureLod(screen_tex, c_uv + vec2(q.x, q.y), 0.0).rgb) / 5.0;
}


float current_rows() {
	if (!follow_zoom) {
		return rows;
	}
	float t = clamp((camera_distance - near_distance) / (far_distance - near_distance), 0.0, 1.0);
	return mix(near_rows, far_rows, t);
}


// Screen size of one cell: height from the row count, width from the atlas cell shape.
vec2 current_cell(vec2 viewport) {
	vec2 atlas_cell = vec2(textureSize(glyph_atlas, 0)) / vec2(float(atlas_columns), float(atlas_rows));
	float height = viewport.y / current_rows();
	return vec2(height * atlas_cell.x / atlas_cell.y, height);
}


float glyph_sample(float idx, int row, vec2 local) {
	vec2 l = clamp(local, 0.0, 0.999);
	return texture(glyph_atlas, vec2((idx + l.x) / float(atlas_columns), (float(row) + l.y) / float(atlas_rows))).r;
}


// bold > 0 thickens strokes: the glyph is also drawn shifted left and right and
// the brightest of the three wins (a faux bold, the atlas has one weight only).
float glyph_at(float idx, int row, vec2 local, vec2 cell, float bold) {
	// The atlas glyph is shrunk to the cell, so average a 3x3 grid to keep thin strokes.
	vec2 step_px = 1.0 / (3.0 * cell);
	vec2 widen = vec2(bold * 0.12, 0.0);
	float g = 0.0;
	for (int i = -1; i <= 1; i++) {
		for (int j = -1; j <= 1; j++) {
			vec2 l = local + vec2(float(i), float(j)) * step_px;
			g += max(glyph_sample(idx, row, l), max(glyph_sample(idx, row, l - widen), glyph_sample(idx, row, l + widen)));
		}
	}
	return min(g / 9.0 * glyph_gain, 1.0);
}


// Edge glyph (index in edge_row) from which neighbours are outside the shape;
// 0 = no clear direction, keep the normal glyph. Screen y grows downward.
float edge_glyph(bool right, bool left, bool down, bool up) {
	bool side = right || left;
	bool vert = down || up;
	if (side && !vert && !(right && left)) {
		return 2.0;  // |
	}
	if (vert && !side && !(down && up)) {
		return 1.0;  // -
	}
	if ((left && up && !right && !down) || (right && down && !left && !up)) {
		return 3.0;  // /
	}
	if ((right && up && !left && !down) || (left && down && !right && !up)) {
		return 4.0;  // \
	}
	return 0.0;
}


int style_at(vec2 uv) {
	return int(round(textureLod(ascii_mask, uv, 0.0).r * 256.0));
}


float ink(int i, int row) {
	return texelFetch(ink_table, ivec2(i, row), 0).r;
}


// Rows are sorted dark -> bright, so a binary search finds the first glyph at
// least as bright as the target; then the closer of it and the one before wins.
// With variation on, every glyph near that brightness is a candidate and the
// surface hash (0..1) picks one. The space never joins, so empty stays empty.
float pick_glyph(float value, int row, float surface_hash) {
	int count = glyph_counts[row];
	float brightest = ink(count - 1, row);
	if (!match_ink || brightest <= 0.0) {
		return min(floor(value * float(count)), float(count - 1));
	}
	float target = value * brightest;
	int lo = 0;
	int hi = count - 1;
	while (lo < hi) {
		int mid = (lo + hi) / 2;
		if (ink(mid, row) < target) {
			lo = mid + 1;
		} else {
			hi = mid;
		}
	}
	if (lo > 0 && target - ink(lo - 1, row) < ink(lo, row) - target) {
		lo -= 1;
	}
	if (lo == 0 || variation <= 0.0) {
		return float(lo);
	}
	float tolerance = variation * brightest;
	int first = lo;
	int last = lo;
	for (int i = 0; i < 8 && first > 1 && target - ink(first - 1, row) <= tolerance; i++) {
		first -= 1;
	}
	for (int i = 0; i < 8 && last < count - 1 && ink(last + 1, row) - target <= tolerance; i++) {
		last += 1;
	}
	return float(min(first + int(surface_hash * float(last - first + 1)), last));
}


void fragment() {
	vec2 size = current_cell(VIEWPORT_SIZE);
	// Pixels from the screen centre, so the grid scales out from the middle while zooming.
	vec2 px = (SCREEN_UV - 0.5) * VIEWPORT_SIZE;
	vec2 cell = floor(px / size);
	vec2 cell_uv = size / VIEWPORT_SIZE;
	vec2 c_uv = (cell + 0.5) * cell_uv + 0.5;
	// Cells cut by the screen border have their centre outside: sample inside instead.
	c_uv = clamp(c_uv, 0.5 / VIEWPORT_SIZE, 1.0 - 0.5 / VIEWPORT_SIZE);

	// This cell's style from the mask, or the global settings where there is none.
	int style = use_mask ? style_at(c_uv) : 0;
	int row = glyph_row;
	float gain = 1.0;
	float fade = depth_fade;
	int flags = 0;
	vec4 style_colour = vec4(1.0, 1.0, 1.0, 0.0);
	float bold = 0.0;
	if (style > 0) {
		vec4 base = texelFetch(style_table, ivec2(0, style), 0);
		row = clamp(int(round(base.x)), 0, atlas_rows - 1);
		gain = base.y;
		fade = base.z;
		flags = int(round(base.w));
		style_colour = texelFetch(style_table, ivec2(1, style), 0);
		bold = texelFetch(style_table, ivec2(2, style), 0).x;
	}

	// The screen texture is linear (before tonemapping); convert to perceived value.
	vec3 col = clamp(cell_colour(c_uv, 0.25 * cell_uv), 0.0, 1.0);
	float lum = pow(dot(col, vec3(0.2126, 0.7152, 0.0722)), 1.0 / 2.2);
	float value = pow(clamp(lum * exposure * gain, 0.0, 1.0), gamma);
	value = clamp((value - black_point) / max(white_point - black_point, 0.001), 0.0, 1.0);

	// Separation, from the four neighbour cells:
	// - depth edge: a neighbour is clearly farther behind (this cell is a silhouette);
	// - style edge: this style has outline on and a neighbour of another style is behind;
	// - gap: a neighbour of another style with gap on is in front, so this background
	//   cell is darkened (never a cell of an outlined style such as the hand).
	float d = linear_depth(c_uv, INV_PROJECTION_MATRIX);
	float d_max = d;
	bool tag_edge = false;
	bool in_gap = false;
	// Neighbours "outside" this cell's shape (clearly behind, or another style
	// behind): right, left, down, up. Their pattern gives the edge direction.
	bool outside[4] = { false, false, false, false };
	vec2 offsets[4] = { vec2(cell_uv.x, 0.0), vec2(-cell_uv.x, 0.0), vec2(0.0, cell_uv.y), vec2(0.0, -cell_uv.y) };
	for (int i = 0; i < 4; i++) {
		// Clamped: past the border the screen textures wrap to the opposite edge.
		vec2 n_uv = clamp(c_uv + offsets[i], 0.5 / VIEWPORT_SIZE, 1.0 - 0.5 / VIEWPORT_SIZE);
		float nd = linear_depth(n_uv, INV_PROJECTION_MATRIX);
		d_max = max(d_max, nd);
		int n_style = use_mask ? style_at(n_uv) : 0;
		outside[i] = (nd - d) / max(d, 0.001) > edge_threshold || (n_style != style && nd > d);
		if (n_style != style) {
			if ((flags & 1) != 0 && nd > d) {
				tag_edge = true;
			}
			int n_flags = n_style > 0 ? int(round(texelFetch(style_table, ivec2(0, n_style), 0).w)) : 0;
			if ((n_flags & 2) != 0 && nd < d && (flags & 1) == 0) {
				in_gap = true;
			}
		}
	}
	float edge = smoothstep(edge_threshold, edge_threshold * 2.0, (d_max - d) / max(d, 0.001));
	value = max(value, edge * edge_strength);
	if (tag_edge) {
		value = max(value, tag_edge_strength);
	}

	// World point this cell shows, snapped to a lattice about one cell wide there.
	// The width is rounded to a power of two, so zooming changes the pattern only
	// at each doubling, and panning moves it with the surface.
	vec3 world = (INV_VIEW_MATRIX * vec4(view_position(c_uv, INV_PROJECTION_MATRIX), 1.0)).xyz;
	float cell_world = size.y * 2.0 * d / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y) * variation_scale;
	float lattice = exp2(round(log2(max(cell_world, 0.001))));
	float surface_hash = hash3(floor(world / lattice + 0.5));

	float near = 1.0 - fade * smoothstep(fade_start, fade_end, d);
	float idx = pick_glyph(value, row, surface_hash);
	int glyph_set_row = row;
	if (direction_glyphs && (edge > 0.5 || tag_edge)) {
		float dir_idx = edge_glyph(outside[0], outside[1], outside[2], outside[3]);
		if (dir_idx > 0.0) {
			idx = dir_idx;
			glyph_set_row = edge_row;
		}
	}
	float glyph = glyph_at(idx, glyph_set_row, fract(px / size), size, bold) * (in_gap ? 1.0 - gap_strength : 1.0);

	float peak = max(col.r, max(col.g, col.b));
	vec3 hue = col / max(peak, 0.001);
	// Distance: saturation falls and the colour shifts to far_colour with depth.
	float far_t = smoothstep(distance_colour_start, distance_colour_end, d);
	float saturation = clamp(tint_saturation + near_saturation_boost * (1.0 - 2.0 * far_t), 0.0, 1.0);
	vec3 tint = mix(mix(vec3(1.0), hue, saturation), style_colour.rgb, style_colour.a);
	tint = mix(tint, far_colour, far_t * distance_colour_strength);
	// Shade ramp by the cell's brightness.
	tint *= mix(vec3(1.0), hue_only(mix(shadow_colour, light_colour, value)), shade_colour_strength);
	// Height above the floor (world y).
	float high_t = smoothstep(height_low, height_high, world.y);
	tint *= mix(vec3(1.0), hue_only(mix(low_colour, vec3(1.0), high_t)), height_colour_strength);
	vec3 ascii = clamp(glyph * tint * mix(min_intensity, 1.0, value) * near, 0.0, 1.0);
	vec3 normal = textureLod(screen_tex, SCREEN_UV, 0.0).rgb;
	// Back to linear: the tonemapper runs after this pass.
	ALBEDO = mix(normal, pow(ascii, vec3(2.2)), blend);
}
