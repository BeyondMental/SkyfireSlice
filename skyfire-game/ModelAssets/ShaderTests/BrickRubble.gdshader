shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

// ==========================================
// BASE MATERIAL (PLASTER/CONCRETE)
// ==========================================
uniform sampler2D base_albedo : source_color, filter_linear_mipmap;
uniform sampler2D base_normal : hint_normal, filter_linear_mipmap;

// ==========================================
// DESTRUCTION NOISE (TRIPLANAR)
// ==========================================
uniform sampler2D destruction_noise : filter_linear_mipmap, hint_default_white;
uniform float destruction_amount : hint_range(0.0, 1.0) = 0.5;
uniform float edge_softness : hint_range(0.001, 0.2) = 0.05;
uniform float noise_scale = 1.0; 

// ==========================================
// EXPOSED BRICK MATERIAL (TRIPLANAR)
// ==========================================
uniform sampler2D brick_albedo : source_color, filter_linear_mipmap;
uniform sampler2D brick_normal : hint_normal, filter_linear_mipmap;
uniform float brick_scale = 1.0;

// ==========================================
// DEPTH & PARALLAX SETTINGS
// ==========================================
uniform float depth_amount : hint_range(0.0, 5.0) = 1.0; 
uniform float brick_recess_depth : hint_range(0.0, 0.5) = 0.05; 
// The color of the internal thickness of the wall
uniform vec3 side_wall_color : source_color = vec3(0.05, 0.05, 0.05);

// Varyings for Triplanar Mapping
varying vec3 world_pos;
varying vec3 triplanar_normal;

void vertex() {
    world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    triplanar_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

// Helper function to sample textures triplanarly
vec4 triplanar_sample(sampler2D p_sampler, vec3 p_weights, vec3 p_pos) {
    vec4 samp = vec4(0.0);
    samp += texture(p_sampler, p_pos.zy) * p_weights.x;
    samp += texture(p_sampler, p_pos.xz) * p_weights.y;
    samp += texture(p_sampler, p_pos.xy) * p_weights.z;
    return samp;
}

void fragment() {
    // 1. Calculate Triplanar Blend Weights based on the vertex normal
    vec3 blend_weights = abs(triplanar_normal);
    blend_weights = normalize(max(blend_weights - 0.2, 0.0));
    blend_weights /= dot(blend_weights, vec3(1.0)); 

    // 2. Read Destruction Noise on the SURFACE
    float surface_noise = triplanar_sample(destruction_noise, blend_weights, world_pos * noise_scale).r;
    float threshold = 1.0 - destruction_amount;
    
    // Mask for the physical hole in the plaster (0.0 = Plaster, 1.0 = Hole)
    float surface_mask = smoothstep(threshold - edge_softness, threshold + edge_softness, surface_noise);

    // 3. Sample Base Textures on the true surface
    vec4 b_albedo = texture(base_albedo, UV);
    vec3 b_normal = texture(base_normal, UV).rgb;

    // 4. Constant Parallax Offset for Bricks
    vec3 camera_pos_world = INV_VIEW_MATRIX[3].xyz;
    vec3 view_dir_world = normalize(world_pos - camera_pos_world);
    float n_dot_v = max(dot(-view_dir_world, triplanar_normal), 0.1);
    
    vec3 recessed_pos = world_pos + view_dir_world * (brick_recess_depth / n_dot_v);

    // 5. Calculate Destruction Noise in the RECESS
    // Sample the noise AGAIN at the recessed position to see if the bricks should exist here
    float recessed_noise = triplanar_sample(destruction_noise, blend_weights, recessed_pos * noise_scale).r;
    float recessed_mask = smoothstep(threshold - edge_softness, threshold + edge_softness, recessed_noise);

    // 6. Sample Brick Textures using the flat recessed position
    vec4 br_albedo = triplanar_sample(brick_albedo, blend_weights, recessed_pos * brick_scale);
    vec3 br_normal = triplanar_sample(brick_normal, blend_weights, recessed_pos * brick_scale).rgb;

    // 7. Calculate Edge Depth (Normal Bending & Fake AO for the plaster rim)
    // Use the surface noise to calculate the rim, because the hole's physical edge is on the surface
    vec2 noise_gradient = vec2(dFdx(surface_noise), dFdy(surface_noise));
    vec3 edge_normal = normalize(vec3(-noise_gradient.x * 50.0, -noise_gradient.y * 50.0, 1.0));
    
    float edge_ring = 1.0 - abs(surface_mask * 2.0 - 1.0); 
    float inner_shadow = mix(1.0, 1.0 - (edge_ring * depth_amount * 0.5), surface_mask);

    // 8. Output ALBEDO
    // First mix the side wall color and the brick texture based on the recessed mask
    vec3 inside_hole_color = mix(side_wall_color, br_albedo.rgb, recessed_mask);
    
    // Then mix the plaster and the inside of the hole based on the surface mask
    ALBEDO = mix(b_albedo.rgb, inside_hole_color, surface_mask);
    ALBEDO *= inner_shadow; 

    // 9. Output NORMAL
    vec3 unpacked_b_n = b_normal * 2.0 - 1.0;
    vec3 unpacked_br_n = br_normal * 2.0 - 1.0;
    
    // For the side walls, we use a flat normal (vec3(0,0,1)) so it doesn't look like bumpy bricks
    vec3 inside_hole_normal = mix(vec3(0.0, 0.0, 1.0), unpacked_br_n, recessed_mask);
    
    vec3 mixed_normal = mix(unpacked_b_n, inside_hole_normal, surface_mask);
    mixed_normal = normalize(mixed_normal + (edge_normal * edge_ring * depth_amount));
    
    NORMAL_MAP = mixed_normal * 0.5 + 0.5;
}