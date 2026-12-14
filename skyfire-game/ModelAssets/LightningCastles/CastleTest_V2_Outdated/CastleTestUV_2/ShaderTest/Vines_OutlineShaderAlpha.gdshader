shader_type spatial;
render_mode cull_disabled, unshaded, depth_draw_always, depth_prepass_alpha;

uniform sampler2D base_texture: source_color, filter_linear_mipmap;
uniform vec4 outline_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float base_outline_width = 1.0;
uniform float min_dist = 5.0;
uniform float max_dist = 25.0;

uniform float noise_scale = 10.0;
uniform float noise_strength = 0.2;

float hash(vec3 p) {
    p = fract(p * 0.3183099 + vec3(0.1));
    p *= 17.0;
    return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

void vertex() {
    vec3 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    float dist_to_camera = distance(CAMERA_POSITION_WORLD, world_pos);

    float distance_factor = 1.0 - smoothstep(min_dist, max_dist, dist_to_camera);

    float noise = hash(VERTEX * noise_scale);
    float noise_factor = 1.0 + (noise - 0.5) * noise_strength;

    float final_width = base_outline_width * distance_factor * noise_factor;

    vec3 extrusion_dir = normalize(VERTEX); // This solved the corners/floating

    VERTEX += extrusion_dir * final_width * 0.02;
}

void fragment() {
    ALBEDO = outline_color.rgb;
	ALPHA = pow(texture(base_texture, UV).a, 2.0);
}