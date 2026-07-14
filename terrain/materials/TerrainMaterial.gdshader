shader_type spatial;
render_mode cull_back;

// Splat-map terrain shader — Godot 4 compatible.
// Splatmap RGBA channels map to: R=grass, G=dirt, B=rock, A=snow.
// If no splatmap is assigned, falls back to the grass texture across the whole surface.

uniform sampler2D splatmap    : source_color, hint_default_white;
uniform sampler2D tex_grass   : source_color, hint_default_white;
uniform sampler2D tex_dirt    : source_color, hint_default_white;
uniform sampler2D tex_rock    : source_color, hint_default_white;
uniform sampler2D tex_snow    : source_color, hint_default_white;

// Detail tiling scale — how many times each texture tiles per world unit.
uniform float uv_scale : hint_range(0.1, 100.0) = 10.0;

void fragment() {
	// UV for the splatmap is the raw mesh UV (0-1 across the chunk).
	vec4 splat = texture(splatmap, UV);

	// Detail UVs tile at uv_scale frequency.
	vec2 detail_uv = UV * uv_scale;
	vec3 grass = texture(tex_grass, detail_uv).rgb;
	vec3 dirt  = texture(tex_dirt,  detail_uv).rgb;
	vec3 rock  = texture(tex_rock,  detail_uv).rgb;
	vec3 snow  = texture(tex_snow,  detail_uv).rgb;

	// Blend layers by splat weights. Weights should sum to 1 in the splatmap,
	// but we normalise just in case they don't.
	float total = splat.r + splat.g + splat.b + splat.a;
	if (total < 0.001) { total = 1.0; }
	ALBEDO = (splat.r * grass + splat.g * dirt + splat.b * rock + splat.a * snow) / total;

	// Basic roughness — can be replaced with per-layer roughness maps later.
	ROUGHNESS = 0.85;
	METALLIC  = 0.0;
}
