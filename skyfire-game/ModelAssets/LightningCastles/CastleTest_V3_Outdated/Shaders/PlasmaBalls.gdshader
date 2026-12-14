shader_type spatial;
render_mode unshaded, blend_add, cull_back;

group_uniforms Plasma_Colors;
uniform vec4 color_background : source_color = vec4(0.0, 0.0, 0.0, 1.0); // keep this black
uniform vec4 color_tendril : source_color = vec4(0.2, 0.6, 1.0, 1.0);
uniform vec4 color_core : source_color = vec4(1.0, 1.0, 1.0, 1.0);

group_uniforms Structure;
uniform float time_speed : hint_range(0.0, 5.0) = 1.0;
uniform float tendril_frequency : hint_range(0.0, 40.0) = 20.0;
uniform float tendril_width : hint_range(0.0, 50.0) = 25.0;
uniform float background_opacity : hint_range(0.0, 1.0) = 0.0;

group_uniforms Core_And_Falloff;
uniform float core_size : hint_range(0.1, 15.0) = 15.0; // Higher = Smaller core
uniform float core_brightness : hint_range(0.0, 5.0) = 1.1;
uniform float rim_power : hint_range(0.0, 10.0) = 1.5;

varying vec3 v_world_pos;
varying vec3 v_world_normal;

// Gyroid Noise Function
float gyroid(vec3 p, float scale) {
    p *= scale;
    return abs(dot(sin(p), cos(p.zxy)));
}

void vertex() {
    v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
    // Setup Vectors in World Space
    vec3 view_dir = normalize(CAMERA_POSITION_WORLD - v_world_pos);
    vec3 normal = normalize(v_world_normal);

    // Calculate NdotV, 1 at center, 0 at edge
    float NdotV = max(0.0, dot(normal, view_dir));

    //Core Glow uses pow() to make a soft ball in the center
    float core_gradient = pow(NdotV, core_size);
    vec3 core_light = color_core.rgb * core_gradient * core_brightness;

    //Tendrils
    float time = TIME * time_speed;
    vec3 p = v_world_pos; // Noise uses world pos so it doesn't swim when object moves

    float noise = gyroid(p + vec3(time * 0.1, time * 0.2, time * 0.1), tendril_frequency);
    float noise_detail = gyroid(p * 1.5 + vec3(0.0, time * -0.1, 0.0), tendril_frequency);

    float chaos = abs(noise + noise_detail);
    float tendril_mask = pow(1.0 / (chaos + 0.05), 2.0);

    // Mask tendrils so they emerge from the core
    tendril_mask *= (0.2 + core_gradient * 3.0);
    tendril_mask = pow(tendril_mask, 1.2) * (tendril_width * .5 ); 
	//edit here for how intense

    vec3 tendril_light = color_tendril.rgb * tendril_mask;

    // Border & Background
    float fresnel = pow(1.0 - NdotV, rim_power);
    vec3 rim_light = color_tendril.rgb * fresnel * 0.5;
    vec3 bg_light = color_background.rgb * background_opacity * NdotV;

    // Final Output
    ALBEDO = bg_light + tendril_light + core_light + rim_light;  
	
}
