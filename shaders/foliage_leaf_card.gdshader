// foliage_leaf_card.gdshader
// For alpha-cutout leaf/branch card meshes (e.g. birch_branch_1.tga).
// Handles: two-sided cards, backface normal flip, fake subsurface scattering
// (leaves glow when backlit), and wind sway driven by vertex position/color.

shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

// --- Textures ---
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap;

// --- Cutout ---
uniform float alpha_scissor_threshold : hint_range(0.0, 1.0) = 0.5;

// --- Surface ---
uniform float normal_strength : hint_range(0.0, 2.0) = 1.0;
uniform float roughness_value : hint_range(0.0, 1.0) = 0.6;
uniform float specular_value : hint_range(0.0, 1.0) = 0.15;

// --- Fake subsurface scattering (leaf translucency when backlit) ---
uniform vec4 subsurface_color : source_color = vec4(0.65, 0.85, 0.25, 1.0);
uniform float subsurface_strength : hint_range(0.0, 4.0) = 1.5;

// --- Wind ---
uniform float wind_strength : hint_range(0.0, 2.0) = 0.15;
uniform float wind_speed : hint_range(0.0, 5.0) = 1.0;
uniform float wind_scale : hint_range(0.0, 2.0) = 0.3;
uniform vec2 wind_direction = vec2(1.0, 0.3);

void vertex() {
	vec3 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 obj_origin = MODEL_MATRIX[3].xyz;

	// Sway mask: use vertex color red channel if you've painted one in
	// (0 = rigid/near trunk, 1 = free-moving leaf tip). Falls back to a
	// height-based guess if no vertex colors are authored.
	float sway_mask = (COLOR.r > 0.001) ? COLOR.r : clamp(VERTEX.y * 0.5 + 0.5, 0.0, 1.0);

	// Per-tree phase offset so instances don't all sway in lockstep.
	float phase = dot(obj_origin.xz, vec2(12.9898, 78.233));
	float t = TIME * wind_speed + phase;

	vec2 sway = wind_direction * sin(t + world_pos.x * wind_scale + world_pos.z * wind_scale);
	VERTEX.x += sway.x * wind_strength * sway_mask;
	VERTEX.z += sway.y * wind_strength * sway_mask;
	VERTEX.y += sin(t * 1.7) * wind_strength * 0.15 * sway_mask;
}

void fragment() {
	vec4 tex = texture(albedo_texture, UV);

	ALBEDO = tex.rgb;
	ALPHA = tex.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_scissor_threshold;

	NORMAL_MAP = texture(normal_texture, UV).rgb;
	NORMAL_MAP_DEPTH = normal_strength;

	// Cards are two-sided (cull_disabled above); flip the normal on
	// backfaces so lighting doesn't look inverted from behind.
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}

	ROUGHNESS = roughness_value;
	SPECULAR = specular_value;

	// BACKLIGHT fakes subsurface scattering: light "bleeding through"
	// the leaf when the sun is behind it. Scaled by alpha so it only
	// applies where there's actual leaf, not empty cutout.
	BACKLIGHT = subsurface_color.rgb * subsurface_strength * tex.a;
}
