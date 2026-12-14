shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;

// --- Wind Physical (Sway) ---
group_uniforms Wind_Physical;
uniform float wind_speed : hint_range(0.0, 5.0) = 1.0;
uniform float wind_strength : hint_range(0.0, 2.0) = 0.2;
uniform sampler2D wind_noise; // The noise texture

// --- Wind Visual (Shadow/Gusts) ---
group_uniforms Wind_Visual;
uniform float shadow_speed : hint_range(0.0, 5.0) = 1.5; // Usually faster than sway
uniform float shadow_strength : hint_range(0.0, 1.0) = 0.5; // How dark the gusts are
uniform float shadow_scale : hint_range(0.01, 1.0) = 0.05; // Smaller number = Bigger shadows

// --- Color ---
group_uniforms Color;
uniform vec4 color_base : source_color = vec4(0.1, 0.3, 0.1, 1.0);
uniform vec4 color_tip : source_color = vec4(0.5, 0.8, 0.2, 1.0);

// --- Interaction ---
group_uniforms Interaction;
uniform vec3 player_position;
uniform float player_displacement_strength : hint_range(0.0, 5.0) = 1.0;
uniform float player_displacement_radius : hint_range(0.0, 5.0) = 1.5;

// --- Culling ---
group_uniforms Culling;
uniform float cull_distance : hint_range(0.0, 200.0) = 50.0;
uniform float cull_transition : hint_range(0.0, 20.0) = 10.0;

group_uniforms Rendering;
uniform sampler2D grass_texture : source_color, filter_nearest;
uniform float alpha_scissor_threshold : hint_range(0.0, 1.0) = 0.5;

// Pass the calculated shadow to the fragment shader
varying float v_wind_shadow;

void vertex() {
	vec3 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float height_factor = 1.0 - UV.y;
	
	// --- 1. PHYSICAL SWAY (Vertex Movement) ---
	// We use a tighter scale (0.2) for the physical wiggle so blades flutter
	float sway_noise = texture(wind_noise, world_pos.xz * 0.2 + vec2(TIME * wind_speed * 0.1)).r;
	
	VERTEX.x += (sway_noise - 0.5) * wind_strength * height_factor;
	VERTEX.z += (sway_noise - 0.5) * wind_strength * height_factor;

	// --- 2. VISUAL SHADOW (Gusts) ---
	// We sample the SAME noise, but at a DIFFERENT scale and speed.
	// We use 'shadow_scale' to make these patches huge (like clouds/gusts).
	// We use 'shadow_speed' to make them move faster than the grass physically wiggles.
	float gust_noise = texture(wind_noise, world_pos.xz * shadow_scale + vec2(TIME * shadow_speed * 0.1)).r;
	
	// Pass this to the fragment shader
	v_wind_shadow = gust_noise;

	// --- 3. PLAYER INTERACTION ---
	float dist_to_player = distance(world_pos, player_position);
	if (dist_to_player < player_displacement_radius) {
		vec3 push_dir_world = normalize(world_pos - player_position);
		push_dir_world.y = 0.0;
		float push_power = (1.0 - (dist_to_player / player_displacement_radius));
		vec3 push_dir_local = (inverse(MODEL_MATRIX) * vec4(push_dir_world, 0.0)).xyz;
		VERTEX += push_dir_local * push_power * player_displacement_strength * height_factor;
	}

	// --- 4. DISTANCE CULLING ---
	float dist_to_cam = distance(CAMERA_POSITION_WORLD, world_pos);
	float cull_scale = 1.0 - smoothstep(cull_distance - cull_transition, cull_distance, dist_to_cam);
	VERTEX *= cull_scale;
	if (cull_scale <= 0.01) { VERTEX = vec3(0.0); }
}

void fragment() {
	vec4 tex_color = texture(grass_texture, UV);
	vec3 gradient_color = mix(color_tip.rgb, color_base.rgb, UV.y);
	vec3 final_albedo = gradient_color * tex_color.rgb;
	
	// --- APPLY WIND SHADOW ---
	// We mix the color towards a darker version based on the gust noise.
	// If v_wind_shadow is 1.0 (Gust), we darken. 
	// The 'shadow_strength' controls how much darker it gets.
	float brightness_factor = mix(1.0, 1.0 - shadow_strength, v_wind_shadow);
	
	ALBEDO = final_albedo * brightness_factor;
	ALPHA = tex_color.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_scissor_threshold;
	NORMAL = normalize(vec3(0.0, 1.0, 0.0));
}