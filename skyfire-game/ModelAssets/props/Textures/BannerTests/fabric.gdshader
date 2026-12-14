shader_type spatial;
render_mode cull_disabled; // Shows both sides of the banner

// --- TEXTURE ---
group_uniforms Visuals;
uniform sampler2D banner_texture : source_color, filter_linear_mipmap;
uniform sampler2D banner_normal : source_color, filter_linear_mipmap;
uniform float roughness : hint_range(0.0, 1.0) = 0.8;

// --- Physics Settings ---
group_uniforms Physics;
uniform float pinned_height = 1.0; // The Y position (local space) where the banner is attached
uniform float wave_speed : hint_range(0.0, 10.0) = 3.0;
uniform float wave_strength : hint_range(0.0, 2.0) = 0.5;
uniform float wave_frequency : hint_range(0.0, 20.0) = 5.0;

void vertex() {
    float dist_from_pin = max(0.0, pinned_height - VERTEX.y);
    
    float wave = sin(VERTEX.x * wave_frequency + TIME * wave_speed);
    
    VERTEX.y += wave * wave_strength * dist_from_pin;
    
    // Slight X compression to simulate fabric bunching up
    VERTEX.x += cos(TIME * wave_speed * 0.7) * (wave_strength * 0.1) * dist_from_pin;
}

void fragment() {
    vec4 tex_color = texture(banner_texture, UV);
	vec3 tex_normal = texture(banner_normal, UV).rgb;
    
    ALBEDO = tex_color.rgb;
    ALPHA = tex_color.a;
    ROUGHNESS = roughness;
	NORMAL =  tex_normal;
    
    // Basic alpha scissor for transparent edges
    if (tex_color.a < 0.5) {
        discard;
    }
}