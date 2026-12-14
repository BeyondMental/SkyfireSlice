shader_type spatial;

// Depth drawing is set to opaque to work with Alpha Hashing, fixing the parallax sorting issue
render_mode cull_disabled, depth_draw_opaque;

// --- POM-POM GENERATION ---
uniform sampler2D noise_map : repeat_enable;
uniform vec4 albedo_color : source_color = vec4(0.35, 0.55, 0.25, 1.0);
uniform float pom_radius : hint_range(0.0, 0.5) = 0.35;
uniform float pom_fuzziness : hint_range(0.0, 0.5) = 0.05;
uniform float noise_influence : hint_range(0.0, 1.0) = 0.15;

// --- DYNAMIC NOISE SCALING ---
uniform vec2 noise_scale = vec2(2.0, 2.0);
uniform vec2 far_noise_scale = vec2(0.5, 0.5); // NEW: The noise scale when viewed from a distance
uniform float noise_fade_distance : hint_range(1.0, 200.0) = 30.0; // NEW: The distance at which the noise scale reaches far_noise_scale

// --- INTERNAL OUTLINE ---
uniform vec3 outline_color : source_color = vec3(0.15, 0.25, 0.15);
uniform float outline_width : hint_range(0.0, 0.5) = 0.05;
uniform float outline_diffuse : hint_range(0.001, 0.5) = 0.05;
uniform float outline_opacity : hint_range(0.0, 1.0) = 0.8;

// --- HEIGHT-BASED TRI-TONE MAPPING ---
uniform vec3 topglow_color : source_color = vec3(0.8, 0.9, 0.3);
uniform float topglow_height : hint_range(-2.0, 10.0) = 2.5;
uniform float topglow_smoothness : hint_range(0.01, 5.0) = 1.0;

uniform vec3 underglow_color : source_color = vec3(0.1, 0.2, 0.3);
uniform float underglow_height : hint_range(-10.0, 10.0) = 0.5;
uniform float underglow_smoothness : hint_range(0.01, 5.0) = 1.0;

// --- EDGE FADING & TRANSPARENCY ---
uniform float edge_fade_power : hint_range(0.1, 5.0) = 2.0;
uniform float edge_fade_threshold : hint_range(0.0, 1.0) = 0.3;
uniform float edge_transparency_width : hint_range(0.0, 0.5) = 0.1;

// --- DISTANCE FADE ---
uniform float max_draw_distance = 100.0;
uniform float fade_transition : hint_range(0.0, 100.0) = 20.0;

// --- WIND ANIMATION ---
uniform sampler2D wind_noise : hint_default_white, repeat_enable;
uniform vec2 wind_direction = vec2(1.0, 0.5);
uniform float wind_speed : hint_range(0.0, 2.0) = 0.15;
uniform float wind_strength : hint_range(0.0, 2.0) = 0.2;
uniform float wind_scale : hint_range(0.0, 5.0) = 0.5;
uniform float height_influence : hint_range(0.0, 1.0) = 0.0;

// --- BILLBOARDING ---
uniform vec3 plane_forward = vec3(0.0, 0.0, 1.0);
uniform float billboard_mix : hint_range(0.0, 1.0) = 1.0;

varying float local_height;

void vertex() {
    // 1. Save local_height BEFORE rotation
    local_height = VERTEX.y;

    // 2. ROLL-LOCKED BILLBOARDING (No Z-axis spinning)
    vec3 world_cam_pos = INV_VIEW_MATRIX[3].xyz;
    vec3 obj_cam_pos = (inverse(MODEL_MATRIX) * vec4(world_cam_pos, 1.0)).xyz;
    vec3 target_dir = normalize(obj_cam_pos);

    vec3 right = vec3(target_dir.z, 0.0, -target_dir.x);

    if (length(right) < 0.001) {
        right = vec3(1.0, 0.0, 0.0);
    } else {
        right = normalize(right);
    }

    vec3 up = cross(target_dir, right);

    vec3 rotated_vertex = right * VERTEX.x + up * VERTEX.y + target_dir * VERTEX.z;
    VERTEX = mix(VERTEX, rotated_vertex, billboard_mix);

    // 3. WIND CALCULATION
    vec3 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    vec2 wind_uv = world_pos.xz * wind_scale + (wind_direction * TIME * wind_speed);

    float w_noise = texture(wind_noise, wind_uv).r - 0.5;
    float sway_multiplier = wind_strength * mix(1.0, max(0.0, local_height), height_influence);

    VERTEX.x += w_noise * sway_multiplier;
    VERTEX.z += w_noise * sway_multiplier;

    // 4. Fakes spherical lighting
    NORMAL = normalize(VERTEX);
}

void fragment() {
    // We calculate camera distance first so we can use it for both noise scaling and distance fading.
    // In the fragment shader, VERTEX is in view space, so its length is the exact distance to the camera.
    float dist_to_cam = length(VERTEX);

    // --- DYNAMIC NOISE SCALING ---
    // Smoothly transition between close noise scale and far noise scale based on distance
    float noise_fade_factor = smoothstep(0.0, noise_fade_distance, dist_to_cam);
    vec2 dynamic_noise_scale = mix(noise_scale, far_noise_scale, noise_fade_factor);

    // 1. Procedural Noise & UV Math (now using dynamic_noise_scale)
    float dist = distance(UV, vec2(0.5));
    float noise_val = texture(noise_map, UV * dynamic_noise_scale).r;
    float distorted_dist = dist + (noise_val - 0.5) * noise_influence;

    // 2. Dynamic Radius & Edge Fading
    float view_dot = max(0.0, dot(VIEW, -NORMAL));

    float edge_visibility = smoothstep(0.0, edge_fade_threshold, view_dot);
    edge_visibility = pow(edge_visibility, edge_fade_power);

    float dynamic_radius = pom_radius * edge_visibility;
    float pom_mask = 1.0 - smoothstep(dynamic_radius - pom_fuzziness, dynamic_radius + pom_fuzziness, distorted_dist);

    float border_x = smoothstep(0.0, 0.05, UV.x) * smoothstep(1.0, 0.95, UV.x);
    float border_y = smoothstep(0.0, 0.05, UV.y) * smoothstep(1.0, 0.95, UV.y);
    float uv_border_fade = border_x * border_y;

    // 3. HEIGHT-BASED COLOR MAPPING
    float under_mask = 1.0 - smoothstep(underglow_height - underglow_smoothness, underglow_height + underglow_smoothness, local_height);
    float top_mask = smoothstep(topglow_height - topglow_smoothness, topglow_height + topglow_smoothness, local_height);

    vec3 final_color = albedo_color.rgb;
    final_color = mix(final_color, underglow_color, under_mask);
    final_color = mix(final_color, topglow_color, top_mask);

    // 4. INTERNAL OUTLINE & DIFFUSION
    float outline_start = dynamic_radius - outline_width;
    float outline_mask = smoothstep(outline_start - outline_diffuse, outline_start + outline_diffuse, distorted_dist);
    final_color = mix(final_color, outline_color, outline_mask * outline_opacity);

    ALBEDO = final_color;

    // 5. DISTANCE FADE CALCULATION (re-using the dist_to_cam variable)
    float distance_alpha = 1.0 - smoothstep(max_draw_distance - fade_transition, max_draw_distance, dist_to_cam);

    // 6. FINAL ALPHA & HASHING
    float transparency_gradient = smoothstep(dynamic_radius, max(0.0, dynamic_radius - edge_transparency_width), distorted_dist);

    float final_alpha = pom_mask * albedo_color.a * uv_border_fade * distance_alpha * transparency_gradient;

    ALPHA = final_alpha;
    ALPHA_SCISSOR_THRESHOLD = 0.2;
}

void light() {
    DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * ATTENUATION;
}