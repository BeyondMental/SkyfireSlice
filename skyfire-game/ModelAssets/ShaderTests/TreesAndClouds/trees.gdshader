shader_type spatial;

render_mode cull_disabled, depth_draw_opaque, depth_prepass_alpha;

// --- POM-POM GENERATION ---
uniform sampler2D noise_map : repeat_enable;
uniform vec4 albedo_color : source_color = vec4(0.35, 0.55, 0.25, 1.0);
uniform float pom_radius : hint_range(0.0, 0.5) = 0.35;
uniform float pom_fuzziness : hint_range(0.0, 0.5) = 0.05;
uniform float noise_influence : hint_range(0.0, 1.0) = 0.15;
uniform vec2 noise_scale = vec2(2.0, 2.0);

// --- INTERNAL OUTLINE (NEW) ---
uniform vec3 outline_color : source_color = vec3(0.15, 0.25, 0.15);
// How thick the outline/shadow is
uniform float outline_width : hint_range(0.0, 0.5) = 0.05;
// How soft/blurry the transition into the outline is
uniform float outline_diffuse : hint_range(0.001, 0.5) = 0.05;
// How transparent the outline is (0.0 = invisible, 1.0 = solid color)
uniform float outline_opacity : hint_range(0.0, 1.0) = 0.8;

// --- HEIGHT-BASED TRI-TONE MAPPING ---
uniform vec3 topglow_color : source_color = vec3(0.8, 0.9, 0.3);
uniform float topglow_height : hint_range(-2.0, 10.0) = 2.5;
uniform float topglow_smoothness : hint_range(0.01, 5.0) = 1.0;

uniform vec3 underglow_color : source_color = vec3(0.1, 0.2, 0.3);
uniform float underglow_height : hint_range(-2.0, 10.0) = 0.5;
uniform float underglow_smoothness : hint_range(0.01, 5.0) = 1.0;

// --- EDGE FADING ---
uniform float edge_fade_power : hint_range(0.1, 5.0) = 2.0;
uniform float edge_fade_threshold : hint_range(0.0, 1.0) = 0.3;

// --- WIND ANIMATION ---
uniform sampler2D wind_noise : hint_default_white, repeat_enable;
uniform vec2 wind_direction = vec2(1.0, 0.5);
uniform float wind_speed : hint_range(0.0, 2.0) = 0.15;
uniform float wind_strength : hint_range(0.0, 2.0) = 0.2;
uniform float wind_scale : hint_range(0.0, 5.0) = 0.5;
uniform float height_influence : hint_range(0.0, 1.0) = 0.0;

varying float local_height;

void vertex() {
    local_height = VERTEX.y;

    vec3 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    vec2 wind_uv = world_pos.xz * wind_scale + (wind_direction * TIME * wind_speed);

    float w_noise = texture(wind_noise, wind_uv).r - 0.5;
    float sway_multiplier = wind_strength * mix(1.0, max(0.0, local_height), height_influence);

    VERTEX.x += w_noise * sway_multiplier;
    VERTEX.z += w_noise * sway_multiplier;
}

void fragment() {
    // 1. Procedural pom-pom shape & UV Border Constraint
    float dist = distance(UV, vec2(0.5));
    float noise_val = texture(noise_map, UV * noise_scale).r;
    float distorted_dist = dist + (noise_val - 0.5) * noise_influence;

    float pom_mask = 1.0 - smoothstep(pom_radius - pom_fuzziness, pom_radius + pom_fuzziness, distorted_dist);

    float border_x = smoothstep(0.0, 0.05, UV.x) * smoothstep(1.0, 0.95, UV.x);
    float border_y = smoothstep(0.0, 0.05, UV.y) * smoothstep(1.0, 0.95, UV.y);
    float uv_border_fade = border_x * border_y;

    // 2. HEIGHT-BASED COLOR MAPPING
    float under_mask = 1.0 - smoothstep(underglow_height - underglow_smoothness, underglow_height + underglow_smoothness, local_height);
    float top_mask = smoothstep(topglow_height - topglow_smoothness, topglow_height + topglow_smoothness, local_height);

    vec3 final_color = albedo_color.rgb;
    final_color = mix(final_color, underglow_color, under_mask);
    final_color = mix(final_color, topglow_color, top_mask);

    // 3. INTERNAL OUTLINE & DIFFUSION
    float outline_start = pom_radius - outline_width;

    // Diffuse parameter to control the smoothness of the line's edge.
    float outline_mask = smoothstep(outline_start - outline_diffuse, outline_start + outline_diffuse, distorted_dist);

    // Mix the base color with the outline color using the mask and your explicit opacity slider
    final_color = mix(final_color, outline_color, outline_mask * outline_opacity);

    ALBEDO = final_color;

    // 4. Edge fade calculation
    float view_dot = abs(dot(VIEW, NORMAL));
    float edge_alpha = smoothstep(0.0, edge_fade_threshold, view_dot);
    edge_alpha = pow(edge_alpha, edge_fade_power);

    ALPHA = pom_mask * albedo_color.a * edge_alpha * uv_border_fade;
}

void light() {
    DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * ATTENUATION;
}