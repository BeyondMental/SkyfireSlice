shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_back, diffuse_toon, specular_toon;

group_uniforms Base_Properties;
uniform vec4 color: source_color = vec4(1.0);
uniform sampler2D Main_tex: source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D Second_tex: source_color, filter_linear_mipmap, repeat_enable;
uniform float base_texture_blend : hint_range(0.0, 1.0) = 0.0;
uniform sampler2D diffuse_curve: repeat_disable;
uniform vec3 drawn_scale = vec3(1.0, 1.0, 1.0);

group_uniforms Normal_Map;
uniform sampler2D normal_map: hint_normal, repeat_enable;
uniform sampler2D second_normal_map: hint_normal, repeat_enable;
uniform float normal_scale: hint_range(-3.0, 3.0) = 1.0;

group_uniforms Specular;
uniform vec4 specular: source_color = vec4(0.3, 0.3, 0.3, 0.5);
uniform sampler2D specular_texture: hint_default_white;
uniform float specular_smoothness : hint_range(0.0, 1.0) = 0.01;

group_uniforms Fresnel_Rim;
uniform float Fresnel_Scale = 1.0;
uniform float Fresnel_MapIntensity = 1.0;
uniform vec4 fresnel: source_color = vec4(0.2, 0.2, 0.2, 0.3);
uniform sampler2D fresnel_texture: hint_default_white;
uniform float fresnel_smoothness : hint_range(0.0, 1.0) = 0.05;

group_uniforms Anisotropy;
uniform float anisotropy_ratio: hint_range(0.0, 1.0) = 0.0;
uniform vec3 anisotropy_direction = vec3(0.0, -1.0, 0.0);
uniform float aniso_map_dir_ratio: hint_range(0.0, 1.0) = 0.0;
uniform sampler2D anisotropy_flowmap: hint_default_black;

// Varyings to save performance
varying vec3 var_spec_color;
varying float var_spec_strength;
varying vec3 var_fresnel_color;
varying float var_fresnel_strength;
varying float var_aniso_ratio;
varying vec3 var_aniso_dir;

varying vec3 local_pos;
varying vec3 local_normal;


void vertex() {
	// VERTEX and NORMAL are in local space here, so store them
	local_pos = VERTEX;
	local_normal = NORMAL;
}

vec2 rotate(vec2 uv, vec2 pivot, float angle){
	mat2 rotation = mat2(vec2(sin(angle), -cos(angle)),
						vec2(cos(angle), sin(angle)));

	uv -= pivot;
	uv = uv * rotation;
	uv += pivot;
	return uv;
}


void fragment() {
    // Base Albedo

	// Use the local normal passed from the vertex shader
	vec3 normal = normalize(local_normal);
	vec3 adjusted_normal = pow(abs(normal), vec3(1.0)); //decreases the blur
	vec3 weights = adjusted_normal / (adjusted_normal.x + adjusted_normal.y + adjusted_normal.z) * 3.0;
	
	// Use local position for UV coordinates instead of world position
	vec2 uv_x = local_pos.zy * drawn_scale.zy;
	vec2 uv_y = local_pos.xz * drawn_scale.xz;
	vec2 uv_z = local_pos.xy * drawn_scale.xy;
	
	//main texture
	vec3 main_x = texture(Main_tex, uv_x).rgb * weights.x;
	vec3 main_y = texture(Main_tex, uv_y).rgb * weights.y;
	vec3 main_z = texture(Main_tex, uv_z).rgb * weights.z;
	
	vec3 main_tex = (main_x + main_y + main_z)/3.0;
	
	//second texture
	vec3 second_x = texture(Second_tex, uv_x).rgb * weights.x;
	vec3 second_y = texture(Second_tex, uv_y).rgb * weights.y;
	vec3 second_z = texture(Second_tex, uv_z).rgb * weights.z;
	
	vec3 second_tex = (second_x + second_y + second_z)/3.0;
	
	vec3 Color_Total = main_tex * (1.0 - base_texture_blend ) + (second_tex * base_texture_blend);
	
	//first normal
	vec3 normal_x = texture(normal_map, uv_x).rgb * weights.x;
	vec3 normal_y = texture(normal_map, uv_y).rgb * weights.y;
	vec3 normal_z = texture(normal_map, uv_z).rgb * weights.z;
	
	vec3 normal_tex = (normal_x + normal_y + normal_z)/3.0;
	
	//second_normal_map
	vec3 second_normal_x = texture(second_normal_map, uv_x).rgb * weights.x;
	vec3 second_normal_y = texture(second_normal_map, uv_y).rgb * weights.y;
	vec3 second_normal_z = texture(second_normal_map, uv_z).rgb * weights.z;
	
	vec3 second_normal_tex = (second_normal_x + second_normal_y + second_normal_z)/3.0;
	
	vec3 Normal_Total = normal_tex * (1.0 - base_texture_blend ) + (second_normal_tex * base_texture_blend);

    //ALBEDO = color.rgb * texture(base_texture, UV).rgb;
	ALBEDO = color.rgb * Color_Total.rgb;
	ALPHA = texture(Main_tex, UV).a ;

    // Apply Normal Map
    NORMAL_MAP = Normal_Total;
    NORMAL_MAP_DEPTH = normal_scale;

    // Specular Masks
    vec4 spec_tex = texture(specular_texture, UV);
    var_spec_color = specular.rgb * spec_tex.rgb;
    var_spec_strength = specular.a * spec_tex.a;

    // Fresnel Masks
    vec4 fres_tex = texture(fresnel_texture, UV * vec2(Fresnel_Scale));
	fres_tex = vec4(pow(fres_tex.r, Fresnel_MapIntensity));
    var_fresnel_color = fresnel.rgb * fres_tex.rgb;
    var_fresnel_strength = fresnel.a * fres_tex.a;

    // Anisotropy Flow
    vec4 flow_tex = texture(anisotropy_flowmap, UV);
    var_aniso_dir = mix(normalize(anisotropy_direction), flow_tex.rgb * 2.0 - 1.0, aniso_map_dir_ratio);
    var_aniso_ratio = anisotropy_ratio * flow_tex.a;

}

void light() {
    // Calculate base Cel Lighting
    vec3 diffuse_sample = textureLod(diffuse_curve, vec2(dot(LIGHT, NORMAL), 0.0), 0.0).rgb;

    // lit_factor is a vec3, properly preserving colored shadows/lighting curves
    vec3 lit_factor = ATTENUATION * diffuse_sample;

    // DIFFUSE_LIGHT multiplies Base Color * Light Node Color * Colored Toon Ramp
    DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * lit_factor;

    // Anisotropic Specular
    vec3 half_vec = normalize(VIEW + LIGHT);

    float aniso = max(0.0, sin(dot(normalize(NORMAL + var_aniso_dir), half_vec) * 3.14159));
    float spec = mix(max(dot(NORMAL, half_vec), 0.0), aniso, var_aniso_ratio);

    float spec_gloss = pow(2.0, 8.0 * (1.0 - var_spec_strength));
    float spec_intensity = smoothstep(0.05, 0.05 + specular_smoothness, pow(max(spec, 0.0), spec_gloss * spec_gloss));

    // RGB lit_factor to accurately tint speculars within colored light regions
    SPECULAR_LIGHT += LIGHT_COLOR * var_spec_color * spec_intensity * lit_factor;

    // Fresnel / Rim Light
    float fresnel_dot = 1.0 - max(dot(NORMAL, VIEW), 0.0);
    float fresnel_threshold = pow(max(1.0 - var_fresnel_strength, 0.0), max(dot(LIGHT, NORMAL), 0.0));
    float fresnel_intensity = smoothstep(fresnel_threshold - fresnel_smoothness / 2.0, fresnel_threshold + fresnel_smoothness / 2.0, fresnel_dot);

    // Uses full RGB lit_factor to accurately tint fresnel within colored light regions
    SPECULAR_LIGHT += LIGHT_COLOR * var_fresnel_color * fresnel_intensity * lit_factor;
}