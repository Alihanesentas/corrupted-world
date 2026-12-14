shader_type spatial;
// Flat code colour of one style, drawn only by the ASCII mask camera:
// r = style number / 256 (ascii_twins.gd), read back by ascii_post.gdshader.
// Skinned twins can mark their hands with a second style: vertices weighted
// mostly to a hand bone (bit set in hand_bones) write hand_code instead.
render_mode unshaded, fog_disabled, shadows_disabled, cull_back;

uniform vec3 code = vec3(0.0);
uniform bool use_hand = false;
uniform vec3 hand_code = vec3(0.0);
// Skin bind index b is a hand bone when bit (b % 16) of hand_bones[b / 16] is set.
uniform int hand_bones[8];
// Same hole as world_cutout.gdshader, so a wall cut open in front of the player
// does not hide the player's glyph set either.
uniform float cutout_margin = 1.0;
uniform bool use_cutout = true;
global uniform vec3 cutout_center;
global uniform float cutout_radius;
// Bit of render layer 20: the mask camera sees only this layer.
const uint MASK_LAYER_BIT = 1u << 19u;

varying float hand;


void vertex() {
	hand = 0.0;
	if (use_hand) {
		for (int k = 0; k < 4; k++) {
			int b = int(BONE_INDICES[k]);
			if (b < 128 && ((hand_bones[b / 16] >> (b % 16)) & 1) != 0) {
				hand += BONE_WEIGHTS[k];
			}
		}
	}
}


void fragment() {
	// Any other camera that still sees layer 20 draws nothing.
	if (CAMERA_VISIBLE_LAYERS != MASK_LAYER_BIT) {
		discard;
	}
	if (use_cutout && cutout_radius > 0.0) {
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
	ALBEDO = hand > 0.5 ? hand_code : code;
}
