shader_type spatial;

uniform sampler2D Main_tex: source_color, repeat_enable;

//uniform sampler2D Normal_tex: source_color, repeat_enable;
uniform sampler2D Roughness_tex:  repeat_enable;
uniform sampler2D AO_tex: repeat_enable;
uniform sampler2D Overlay_tex: source_color, repeat_enable;

uniform vec4 colorOffset : source_color;
uniform float colorOffsetAmount = 1.0;

uniform sampler2D texture_x: repeat_enable;
uniform sampler2D Normal_Tex: hint_normal, repeat_enable;
uniform float scale = 1.0;
uniform vec3 drawn_scale = vec3(1.0, 1.0, 1.0);
uniform float overlayAmount = 1.0;
uniform float overlayOffset : hint_range(-0.2, .5) = 0.0;

// Passes local space data from vertex to fragment shader
varying vec3 local_pos;
varying vec3 local_normal;


void vertex() {
	// VERTEX and NORMAL are in local space here, so store them
	local_pos = VERTEX;
	local_normal = NORMAL;
}
vec2 rotate(vec2 uv, vec2 pivot, float angle)
{
	mat2 rotation = mat2(vec2(sin(angle), -cos(angle)),
						vec2(cos(angle), sin(angle)));
	
	uv -= pivot;
	uv = uv * rotation;
	uv += pivot;
	return uv;
}

void fragment() {
	
	// Use the local normal passed from the vertex shader
	vec3 normal = normalize(local_normal);
	vec3 adjusted_normal = pow(abs(normal), vec3(1.0)); //decreases the blur
	vec3 weights = adjusted_normal / (adjusted_normal.x + adjusted_normal.y + adjusted_normal.z) * 3.0;


	// Use local position for UV coordinates instead of world position
	vec2 uv_x = local_pos.zy * drawn_scale.zy;
	vec2 uv_y = local_pos.xz * drawn_scale.xz;
	vec2 uv_z = local_pos.xy * drawn_scale.xy;

	vec3 rough_x = texture(texture_x, uv_x * scale).rgb * weights.x;
	vec3 rough_y = texture(texture_x, uv_y * scale).rgb * weights.y;
	vec3 rough_z = texture(texture_x, uv_z * scale).rgb * weights.z;

	vec3 rough = (rough_x + rough_y + rough_z)/3.0;
	//vec3 overlay_tex = (overlay_x + overlay_y + overlay_z)/3.0;
	vec3 overlay_tex = texture(Overlay_tex, UV).rgb;

	//vec3 main_tex = texture(Main_tex, UV * drawn_scale).rgb;

	
	vec3 main_x = texture(Main_tex, uv_x).rgb * weights.x;
	vec3 main_y = texture(Main_tex, uv_y).rgb * weights.y;
	vec3 main_z = texture(Main_tex, uv_z).rgb * weights.z;

    //theTexture = main_x.get_image;
	
	vec3 main_tex = (main_x + main_y + main_z)/3.0;
	
	

	main_tex = main_tex * (colorOffset.rgb * colorOffsetAmount);
	ALBEDO = main_tex * clamp((rough + overlayAmount), 0.6 - overlayOffset, .8 - overlayOffset) * (overlay_tex);

	/*
	vec3 norm_x = texture(Normal_tex, uv_x).rgb * weights.x;
	vec3 norm_y = texture(Normal_tex, uv_y).rgb * weights.y;
	vec3 norm_z = texture(Normal_tex, uv_z).rgb * weights.z;

	vec3 normal_tex = clamp((norm_x + norm_y + norm_z) , 0.0, 1.0);
	NORMAL_MAP= normal_tex;*/

	vec3 roughness_x = texture(Roughness_tex, uv_x).rgb * weights.x;
	vec3 roughness_y = texture(Roughness_tex, uv_y).rgb * weights.y;
	vec3 roughness_z = texture(Roughness_tex, uv_z).rgb * weights.z;

	vec3 roughness_tex = (roughness_x + roughness_y + roughness_z)/3.0;
	ROUGHNESS = roughness_tex.r;

	vec3 AO_x = texture(AO_tex, uv_x).rgb * weights.x;
	vec3 AO_y = texture(AO_tex, uv_y).rgb * weights.y;
	vec3 AO_z = texture(AO_tex, uv_z).rgb * weights.z;

	vec3 AO_texture = (AO_x + AO_y + AO_z)/3.0;
	AO = AO_texture.r;

	vec3 norm_x = texture(Normal_Tex, uv_x).rgb * weights.x;
	vec3 norm_y = texture(Normal_Tex, uv_y).rgb * weights.y;
	vec3 norm_z = texture(Normal_Tex, uv_z).rgb * weights.z;

	vec3 normal_texture = (norm_x + norm_y + norm_z)/3.0;
	//ALBEDO = normal_texture;
	//NORMAL = normal_texture;
	//NORMAL_MAP_DEPTH = normal_texture;
	//NORMAL = vec3(0.0) ;

	//ALBEDO = main_tex * clamp((rough * 7.0 + .9), 0.0, 1.0);
	//ALBEDO = clamp(main_tex + (rough * .15), 0.0, 1.0);
	//rough *= (overlayAmount + roughOffset) *.5;
	//ROUGHNESS = clamp(rough.x, .4, 1.0 );
	//ROUGHNESS = 1.0;
}