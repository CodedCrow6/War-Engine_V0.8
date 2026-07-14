// terrain_master.gdshader
//
// Procedural terrain texturing: no splatmap required. Layers are
// blended by slope and world-space height, which covers most natural
// terrain without hand-painting anything:
//
//   ROCK  - appears on steep slopes (any height), triplanar mapped so
//           cliff faces don't stretch the way planar UVs would.
//   MUD   - appears in low, flat areas (riverbanks, depressions).
//   GRASS / DIRT - split the remaining area using a noise "patchiness"
//           mask, so transitions look organic rather than banded.
//
// A large-scale world-position noise subtly tints the final albedo to
// break up obvious texture tiling. Everything is a tweakable uniform -
// tune slope/height thresholds first, patchiness and macro variation
// second.

shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// ---------------------------------------------------------------
// Grass
// ---------------------------------------------------------------
uniform sampler2D grass_albedo : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D grass_normal : hint_normal, filter_linear_mipmap;
uniform sampler2D grass_orm : hint_default_white, filter_linear_mipmap; // R = AO, G = roughness
uniform float grass_roughness : hint_range(0.0, 1.0) = 0.9;
uniform float grass_uv_scale : hint_range(0.1, 8.0) = 1.0;

// ---------------------------------------------------------------
// Dirt / gravel
// ---------------------------------------------------------------
uniform sampler2D dirt_albedo : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D dirt_normal : hint_normal, filter_linear_mipmap;
uniform sampler2D dirt_orm : hint_default_white, filter_linear_mipmap;
uniform float dirt_roughness : hint_range(0.0, 1.0) = 0.85;
uniform float dirt_uv_scale : hint_range(0.1, 8.0) = 1.0;

// ---------------------------------------------------------------
// Rock (triplanar - used on steep slopes)
// ---------------------------------------------------------------
uniform sampler2D rock_albedo : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D rock_normal : hint_normal, filter_linear_mipmap;
uniform sampler2D rock_orm : hint_default_white, filter_linear_mipmap;
uniform float rock_roughness : hint_range(0.0, 1.0) = 0.95;
// World-space texture scale (units of meters per tile, roughly) since
// this samples by world position, not mesh UV.
uniform float rock_world_scale : hint_range(0.01, 1.0) = 0.15;

// ---------------------------------------------------------------
// Mud / wet ground (low, flat areas)
// ---------------------------------------------------------------
uniform sampler2D mud_albedo : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D mud_normal : hint_normal, filter_linear_mipmap;
uniform sampler2D mud_orm : hint_default_white, filter_linear_mipmap;
uniform float mud_roughness : hint_range(0.0, 1.0) = 0.35; // wet = glossier
uniform float mud_uv_scale : hint_range(0.1, 8.0) = 1.0;

// ---------------------------------------------------------------
// Blend controls
// ---------------------------------------------------------------
uniform float rock_slope_start : hint_range(0.0, 1.0) = 0.35; // slope where rock starts appearing
uniform float rock_slope_end : hint_range(0.0, 1.0) = 0.65;   // slope where it's 100% rock

uniform float mud_height_max : hint_range(0.0, 600.0) = 40.0;   // mud fades out above this world Y
uniform float mud_height_blend : hint_range(0.0, 200.0) = 20.0;
uniform float mud_slope_limit : hint_range(0.0, 1.0) = 0.15;    // mud only on near-flat ground

uniform float grass_dirt_noise_scale : hint_range(0.001, 0.2) = 0.02;
uniform float dirt_patchiness : hint_range(0.0, 2.0) = 1.0; // higher = more dirt

// ---------------------------------------------------------------
// Macro variation (breaks up tiling at a distance)
// ---------------------------------------------------------------
uniform float macro_noise_scale : hint_range(0.001, 0.1) = 0.01;
uniform float macro_variation_strength : hint_range(0.0, 0.5) = 0.12;

varying vec3 world_pos_v;
varying vec3 world_normal_v;

void vertex() {
	world_pos_v = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal_v = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

// --- Noise helpers (procedural, no texture needed) ---
float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

// --- Triplanar helpers (rock layer only) ---
vec4 triplanar_albedo(sampler2D tex, vec3 world_pos, vec3 blend, float tex_scale) {
	vec4 x = texture(tex, world_pos.zy * tex_scale);
	vec4 y = texture(tex, world_pos.xz * tex_scale);
	vec4 z = texture(tex, world_pos.xy * tex_scale);
	return x * blend.x + y * blend.y + z * blend.z;
}

// Identical logic to triplanar_albedo above, but kept as a separate
// function because Godot's shader compiler requires every call site of
// a function to use sampler2D arguments with matching texture hint /
// filter / repeat settings. rock_orm (hint_default_white) can't share
// a function with rock_albedo (source_color) even though the math is
// the same.
vec4 triplanar_orm(sampler2D tex, vec3 world_pos, vec3 blend, float tex_scale) {
	vec4 x = texture(tex, world_pos.zy * tex_scale);
	vec4 y = texture(tex, world_pos.xz * tex_scale);
	vec4 z = texture(tex, world_pos.xy * tex_scale);
	return x * blend.x + y * blend.y + z * blend.z;
}

// Whiteout-blended triplanar normal mapping - keeps cliff normals
// coherent across all three projected axes instead of just averaging
// raw samples (which looks wrong on steep or overhanging faces).
vec3 triplanar_normal(sampler2D tex, vec3 world_pos, vec3 blend, vec3 world_normal, float tex_scale) {
	vec3 tnormal_x = texture(tex, world_pos.zy * tex_scale).rgb * 2.0 - 1.0;
	vec3 tnormal_y = texture(tex, world_pos.xz * tex_scale).rgb * 2.0 - 1.0;
	vec3 tnormal_z = texture(tex, world_pos.xy * tex_scale).rgb * 2.0 - 1.0;

	tnormal_x = vec3(tnormal_x.xy + world_normal.zy, world_normal.x);
	tnormal_y = vec3(tnormal_y.xy + world_normal.xz, world_normal.y);
	tnormal_z = vec3(tnormal_z.xy + world_normal.xy, world_normal.z);

	vec3 axis_sign = sign(world_normal);
	tnormal_x.z *= axis_sign.x;
	tnormal_y.z *= axis_sign.y;
	tnormal_z.z *= axis_sign.z;

	vec3 result = normalize(
		tnormal_x.zyx * blend.x +
		tnormal_y.xzy * blend.y +
		tnormal_z.xyz * blend.z
	);
	return result * 0.5 + 0.5;
}

void fragment() {
	float slope = 1.0 - clamp(world_normal_v.y, 0.0, 1.0); // 0 = flat, 1 = vertical
	float height = world_pos_v.y;

	// --- Layer weights ---
	float rock_w = smoothstep(rock_slope_start, rock_slope_end, slope);

	float mud_height_w = 1.0 - smoothstep(mud_height_max, mud_height_max + mud_height_blend, height);
	float mud_slope_w = 1.0 - smoothstep(mud_slope_limit * 0.5, mud_slope_limit, slope);
	float mud_w = mud_height_w * mud_slope_w * (1.0 - rock_w);

	float remaining = clamp(1.0 - rock_w - mud_w, 0.0, 1.0);
	float patch_noise = value_noise(world_pos_v.xz * grass_dirt_noise_scale);
	float dirt_w = remaining * clamp(patch_noise * dirt_patchiness, 0.0, 1.0);
	float grass_w = remaining - dirt_w;

	float total = max(rock_w + mud_w + dirt_w + grass_w, 0.0001);
	rock_w /= total;
	mud_w /= total;
	dirt_w /= total;
	grass_w /= total;

	// --- Sample layers ---
	vec2 uv_grass = UV * grass_uv_scale;
	vec2 uv_dirt = UV * dirt_uv_scale;
	vec2 uv_mud = UV * mud_uv_scale;

	vec4 grass_tex = texture(grass_albedo, uv_grass);
	vec4 dirt_tex = texture(dirt_albedo, uv_dirt);
	vec4 mud_tex = texture(mud_albedo, uv_mud);

	vec3 triplanar_blend = pow(abs(world_normal_v), vec3(4.0));
	triplanar_blend /= (triplanar_blend.x + triplanar_blend.y + triplanar_blend.z);
	vec4 rock_tex = triplanar_albedo(rock_albedo, world_pos_v, triplanar_blend, rock_world_scale);

	vec3 grass_n = texture(grass_normal, uv_grass).rgb;
	vec3 dirt_n = texture(dirt_normal, uv_dirt).rgb;
	vec3 mud_n = texture(mud_normal, uv_mud).rgb;
	vec3 rock_n = triplanar_normal(rock_normal, world_pos_v, triplanar_blend, world_normal_v, rock_world_scale);

	vec3 grass_orm_s = texture(grass_orm, uv_grass).rgb;
	vec3 dirt_orm_s = texture(dirt_orm, uv_dirt).rgb;
	vec3 mud_orm_s = texture(mud_orm, uv_mud).rgb;
	vec3 rock_orm_s = triplanar_orm(rock_orm, world_pos_v, triplanar_blend, rock_world_scale).rgb;

	// --- Blend ---
	vec3 albedo = grass_tex.rgb * grass_w + dirt_tex.rgb * dirt_w + rock_tex.rgb * rock_w + mud_tex.rgb * mud_w;
	vec3 normal = grass_n * grass_w + dirt_n * dirt_w + rock_n * rock_w + mud_n * mud_w;
	float ao = grass_orm_s.r * grass_w + dirt_orm_s.r * dirt_w + rock_orm_s.r * rock_w + mud_orm_s.r * mud_w;
	float rough_mask = grass_orm_s.g * grass_w + dirt_orm_s.g * dirt_w + rock_orm_s.g * rock_w + mud_orm_s.g * mud_w;
	float roughness = grass_roughness * grass_w + dirt_roughness * dirt_w + rock_roughness * rock_w + mud_roughness * mud_w;

	// --- Macro variation (large-scale tint to break up tiling) ---
	float macro = value_noise(world_pos_v.xz * macro_noise_scale);
	vec3 macro_tint = mix(vec3(1.0 - macro_variation_strength), vec3(1.0 + macro_variation_strength), macro);
	albedo *= macro_tint;

	ALBEDO = albedo;
	NORMAL_MAP = normal;
	NORMAL_MAP_DEPTH = 1.0;
	AO = ao;
	AO_LIGHT_AFFECT = 0.5;
	ROUGHNESS = clamp(roughness * rough_mask * 1.5, 0.0, 1.0);
	METALLIC = 0.0;
}
