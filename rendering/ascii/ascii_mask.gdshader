shader_type spatial;
// Flat code colour of one AsciiTag, drawn only by the ASCII mask camera:
// r = glyph set, g = brightness, b = depth fade (decoded in ascii_post.gdshader).
render_mode unshaded, fog_disabled, shadows_disabled, cull_back;

uniform vec3 code = vec3(0.0);
// Same hole as world_cutout.gdshader, so a wall cut open in front of the player
// does not hide the player's glyph set either.
uniform float cutout_margin = 1.0;
global uniform vec3 cutout_center;
global uniform float cutout_radius;
// Bit of render layer 20: the mask camera sees only this layer.
const uint MASK_LAYER_BIT = 1u << 19u;


void fragment() {
	// Any other camera that still sees layer 20 draws nothing.
	if (CAMERA_VISIBLE_LAYERS != MASK_LAYER_BIT) {
		discard;
	}
	if (cutout_radius > 0.0) {
		vec3 player_view = (VIEW_MATRIX * vec4(cutout_center, 1.0)).xyz;
		float player_depth = -player_view.z;
		float depth = -VERTEX.z;
		float r = cutout_radius / player_depth;
		// No dither here: a solid hole of the dithered edge's mean size.
		if (depth < player_depth - cutout_margin
				&& length(VERTEX.xy / depth - player_view.xy / player_depth) < r * 0.8) {
			discard;
		}
	}
	ALBEDO = code;
}
