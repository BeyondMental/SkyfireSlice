shader_type spatial;
//render_mode cull_disabled, unshaded, depth_draw_always, depth_prepass_alpha;
render_mode blend_mix, depth_draw_always, cull_disabled, diffuse_toon, specular_toon;

group_uniforms Base_Properties;
uniform vec4 color: source_color = vec4(1.0);
uniform sampler2D base_texture: source_color, filter_linear_mipmap;
uniform sampler2D base_texture2: source_color, filter_linear_mipmap;
uniform float base_texture_blend : hint_range(0.0, 1.0) = 0.0;
uniform float texture_scale_x = 1.0;
uniform float texture_scale_y = 1.0;
uniform float texture_move_x = 0.0;
uniform float texture_move_y = 0.0;
uniform sampler2D diffuse_curve: repeat_disable;

group_uniforms Normal_Map;
uniform sampler2D normal_texture: hint_normal;
uniform sampler2D normal_texture2: hint_normal;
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

void fragment() {
    // Base Albedo
	vec2 tex_edit_scale = vec2(texture_scale_x, texture_scale_y);
	vec2 tex_edit_move  = vec2(texture_move_x,texture_move_y);

	vec4 base_tex = texture(base_texture, UV * tex_edit_scale + tex_edit_move);
	vec4 base_tex2 = texture(base_texture2, UV * tex_edit_scale + tex_edit_move);
	//vec4 base_Total = (( - base_texture_blend)) + ( ( - (1.0- )) )/2.0;
	vec4 base_Total = base_tex * (1.0 -base_texture_blend ) + (base_tex2 * base_texture_blend );


	vec4 normal_tex = texture(normal_texture, UV * tex_edit_scale + tex_edit_move);
	vec4 normal_tex2 = texture(normal_texture2, UV * tex_edit_scale + tex_edit_move);
	//vec4 base_Total = (( - base_texture_blend)) + ( ( - (1.0- )) )/2.0;
	vec4 normal_Total = normal_tex * (1.0 -base_texture_blend ) + (normal_tex2 * base_texture_blend );

	ALBEDO =  clamp(color.rgb, 0.0, 1.0) * base_Total.rgb;


    // Apply Normal Map
    NORMAL_MAP = normal_Total.rgb;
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
	//ALPHA = clamp(texture(base_texture, UV).a * 2.0, 0.0, 1.0) ;
	ALPHA = clamp(texture(base_texture, UV * tex_edit_scale + tex_edit_move).a * 2.0, 0.0, 1.0);
	ALPHA_HASH_SCALE = 1.0;
}

void light() {
    // Calculate base Cel Lighting
    vec3 diffuse_sample = textureLod(diffuse_curve, vec2(dot(LIGHT, NORMAL), 0.0), 0.0).rgb;

    // lit_factor is a vec3, properly preserving colored shadows/lighting curves
    vec3 lit_factor = ATTENUATION * diffuse_sample;

    // DIFFUSE_LIGHT multiplies Base Color * Light Node Color * Colored Toon Ramp
    DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * lit_factor * 0.5;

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