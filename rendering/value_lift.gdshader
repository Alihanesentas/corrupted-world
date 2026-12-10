shader_type spatial;
// Makes a textured character read well through the black and white ASCII filter:
// turns the texture to grey, lifts it into a bright value range (so the player sits
// on top of the brightness ladder) and adds a rim light that outlines the silhouette.

// Untextured models (e.g. the mannequin) leave this empty: it then reads as white.
uniform sampler2D albedo_texture : source_color, hint_default_white, filter_linear_mipmap;
// Darkest and brightest grey the texture is mapped to.
uniform float min_value : hint_range(0.0, 1.0) = 0.55;
uniform float max_value : hint_range(0.0, 1.0) = 1.0;
// Stretches mid tones before mapping, so dark armour still shows detail.
uniform float contrast : hint_range(0.5, 4.0) = 2.0;
// Multiplies the grey result: white keeps the player neutral, enemies get a faint rust.
uniform vec3 tint : source_color = vec3(1.0);
uniform float self_light : hint_range(0.0, 2.0) = 0.6;
uniform float rim_strength : hint_range(0.0, 2.0) = 0.8;
uniform float rim_width : hint_range(1.0, 8.0) = 3.0;

void fragment() {
	vec3 tex = texture(albedo_texture, UV).rgb;
	float value = dot(tex, vec3(0.299, 0.587, 0.114));
	value = mix(min_value, max_value, clamp(value * contrast, 0.0, 1.0));
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), rim_width);
	ALBEDO = vec3(value) * tint;
	ROUGHNESS = 0.8;
	EMISSION = vec3(value * self_light) * tint + vec3(rim * rim_strength);
}
