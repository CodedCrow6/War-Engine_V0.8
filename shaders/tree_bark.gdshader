// tree_bark.gdshader
// For the trunk/branch bark mesh. Opaque, tiling PBR material with
// a subtle height-based sway so the canopy end of branches moves
// slightly while the trunk base stays rigid.

shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// --- Textures ---
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap;
// Packed ORM (R = AO, G = roughness, B = metallic). If you don't have a
// packed map yet, leave this as the default white texture — AO/roughness
// multipliers below still work, metallic just stays at 0.
uniform sampler2D orm_texture : hint_default_white, filter_linear_mipmap;

uniform float normal_strength : hint_range(0.0, 2.0) = 1.0;
uniform float roughness_value : hint_range(0.0, 1.0) = 0.85;
uniform float ao_strength : hint_range(0.0, 1.0) = 1.0;
uniform vec2 uv_scale = vec2(1.0, 1.0);

// --- Trunk/branch sway ---
uniform float trunk_sway_strength : hint_range(0.0, 1.0) = 0.03;
uniform float trunk_sway_speed : hint_range(0.0, 5.0) = 0.6;
// Height (in local units) over which sway ramps from 0 (base) to full.
uniform float trunk_height : hint_range(0.1, 50.0) = 6.0;

void vertex() {
	vec3 obj_origin = MODEL_MATRIX[3].xyz;
	float phase = dot(obj_origin.xz, vec2(12.9898, 78.233));
	float t = TIME * trunk_sway_speed + phase;

	// Ease-in with height so the base of the trunk never moves and
	// higher branches sway progressively more.
	float height_factor = clamp(VERTEX.y / trunk_height, 0.0, 1.0);
	height_factor *= height_factor;

	VERTEX.x += sin(t) * trunk_sway_strength * height_factor;
	VERTEX.z += cos(t * 0.8) * trunk_sway_strength * height_factor;
}

void fragment() {
	vec2 uv = UV * uv_scale;

	ALBEDO = texture(albedo_texture, uv).rgb;

	vec3 orm = texture(orm_texture, uv).rgb;
	AO = mix(1.0, orm.r, ao_strength);
	AO_LIGHT_AFFECT = 0.5;
	ROUGHNESS = roughness_value * orm.g;
	METALLIC = orm.b;

	NORMAL_MAP = texture(normal_texture, uv).rgb;
	NORMAL_MAP_DEPTH = normal_strength;
}
