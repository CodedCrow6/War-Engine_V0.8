// Water Body Shader with fresnel shading and normalmap based wave implementation
shader_type spatial;

// Colors
uniform vec4 primary_color: source_color;
uniform vec4 secondary_color: source_color;

// Roughness
uniform float roughness = 0.2;

// Normal map textures
uniform sampler2D normalmap_a: hint_normal;
uniform sampler2D normalmap_b: hint_normal;

// Normal map tuning parameters
uniform float normalmap_a_strength: hint_range(0.0, 1.0, 0.01) = 0.3;
uniform float normalmap_b_strength: hint_range(0.0, 1.0, 0.01) = 0.4;

// Wave Simulation Parameters
uniform vec2 movement_direction =  vec2(0.1,0.1);
uniform float movement_strength = 0.5;
uniform float uv_scale = 1.0;

// Build in texture references
uniform sampler2D screen_texture: hint_screen_texture, repeat_disable, filter_nearest;
uniform sampler2D depth_texture: hint_depth_texture, repeat_disable, filter_nearest;

// Depth values
uniform float depth_distance: hint_range(0.0, 20.0, 0.1) = 4.0;
uniform float beers_law: hint_range(0.0, 20.0, 0.1) = 12.0;
uniform float water_transparency: hint_range(0.0, 1.0, 0.01) = 0.05;


// Calculates fresnel effect value and returns a value of type float
float fresnel(float amount, vec3 normal, vec3 view){
	return pow((1.0 - clamp(dot(normalize(normal), normalize(view)),0.0, 1.0)), amount);
}


// Draws to every pixel of the screen
void fragment() {
	// Get Depth and Screen Textures
	float depth = textureLod(depth_texture, SCREEN_UV, 0.0).r;
	vec3 screen = textureLod(screen_texture, SCREEN_UV, 0.0).rgb;
	
	// Get depth in world position (Y)
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, depth);
	vec4 world = INV_VIEW_MATRIX * INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	float depth_texture_y = world.y / world.w;
	float vertex_y = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).y;
	
	// Set depth blend and adjust with beers law
	float depth_blend = clamp((vertex_y - depth_texture_y) / depth_distance, 0.0, 1.0);
	depth_blend  = exp(-depth_blend * beers_law);
		
	// Calculate and add fresnel effect
	float basic_fresnel =  fresnel(3.0, NORMAL, VIEW);
	vec2 uv = UV * uv_scale;
	vec2 uv_movement = movement_direction * TIME * movement_strength;
	
	// Adjust the strength of normal textures and display
	vec3 normalmap = texture(normalmap_a, uv + uv_movement).rgb * normalmap_a_strength;
	normalmap += texture(normalmap_b, uv - uv_movement).rgb *  normalmap_b_strength;
	
	// Set depth color mix from depth blend and get final color mix using screen texture
	vec3 depth_color = mix(secondary_color, primary_color, depth_blend).rgb;
	vec3 final_color = mix(depth_color.rgb, screen, water_transparency);
	
	// Set built-in's
	ALBEDO = mix(final_color, screen, depth_blend * (1.0 - basic_fresnel));
	ROUGHNESS = roughness * (1.0 - basic_fresnel);
	NORMAL_MAP = normalmap;
}