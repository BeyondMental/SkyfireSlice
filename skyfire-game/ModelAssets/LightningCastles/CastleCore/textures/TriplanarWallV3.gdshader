shader_type spatial;

uniform sampler2D Main_tex: source_color, repeat_enable;
uniform sampler2D Main_tex2: source_color, repeat_enable;

/*
uniform sampler2D rough_1: source_color, repeat_enable;
uniform sampler2D normal_tex_1: source_color, repeat_enable;
uniform sampler2D AO_tex_1: source_color, repeat_enable;
uniform sampler2D rough_2: source_color, repeat_enable;
uniform sampler2D normal_tex_2: source_color, repeat_enable;
uniform sampler2D AO_tex_2: source_color, repeat_enable;*/

uniform sampler2D mask: source_color, repeat_enable;

uniform vec4 colorOffset : source_color;
uniform float colorOffsetAmount = 1.0;
uniform float colorAddingAmount = 1.0;

uniform float normalAmount = 1.0;
uniform float scale = 1.0;
uniform float ambientOffset : hint_range(-0.5, 1.0) = 0.0;
uniform float ambientDarkness : hint_range(0.0, 0.8) = .1;
uniform float smoothstep1 : hint_range(0.0, 1.0) = .5;
uniform float smoothstep2 : hint_range(0.0, 1.0) = .5;

void fragment() {
	vec4 vertex = INV_VIEW_MATRIX * vec4(VERTEX, 1.0);
	vec3 normal = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 adjusted_normal = pow(abs(normal), vec3(1.0));//decreases the blur
	vec3 weights = adjusted_normal / (adjusted_normal.x + adjusted_normal.y + adjusted_normal.z) * 3.0;

	vec2 uv_x = vertex.zy * scale;
	vec2 uv_y = vertex.xz * scale;
	vec2 uv_y_Mask = vertex.xz * 3.0;
	vec2 uv_z = vertex.xy * scale;
	
	vec3 maskTexture = texture(mask, UV).rgb;
	vec3 maskTexture2 = texture(mask, UV).rgb;
	
	vec3 maskTexture_x_1 = texture(mask, uv_x).rgb * weights.x;
	vec3 maskTexture_y_1 = texture(mask, uv_y_Mask).rgb * weights.y;
	vec3 maskTexture_z_1 = texture(mask, uv_z).rgb * weights.z;
	
	vec3 MaskTextureTotal_1 = (maskTexture_x_1 + maskTexture_y_1 + maskTexture_z_1)/3.0;
	/*
	vec3 rough_x_1 = texture(rough_1, uv_x).rgb * weights.x;
	vec3 rough_y_1 = texture(rough_1, uv_y).rgb * weights.y;
	vec3 rough_z_1 = texture(rough_1, uv_z).rgb * weights.z;
	
	vec3 rough_x_2 = texture(rough_2, uv_x).rgb * weights.x;
	vec3 rough_y_2 = texture(rough_2, uv_y).rgb * weights.y;
	vec3 rough_z_2 = texture(rough_2, uv_z).rgb * weights.z;

	vec3 normal_x_1 = texture(normal_tex_1, uv_x).rgb * weights.x;
	vec3 normal_y_1 = texture(normal_tex_1, uv_y).rgb * weights.y;
	vec3 normal_z_1 = texture(normal_tex_1, uv_z).rgb * weights.z;
	
	vec3 normal_x_2 = texture(normal_tex_2, uv_x).rgb * weights.x;
	vec3 normal_y_2 = texture(normal_tex_2, uv_y).rgb * weights.y;
	vec3 normal_z_2 = texture(normal_tex_2, uv_z).rgb * weights.z;
	
	vec3 AO_x_1 = texture(AO_tex_1, uv_x).rgb * weights.x;
	vec3 AO_y_1 = texture(AO_tex_1, uv_y).rgb * weights.y;
	vec3 AO_z_1 = texture(AO_tex_1, uv_z).rgb * weights.z;
	
	vec3 AO_x_2 = texture(AO_tex_2, uv_x).rgb * weights.x;
	vec3 AO_y_2 = texture(AO_tex_2, uv_y).rgb * weights.y;
	vec3 AO_z_2 = texture(AO_tex_2, uv_z).rgb * weights.z;
	
	vec3 rough_total_1 = (rough_x_1 + rough_y_1 + rough_z_1)/3.0;
	vec3 normals_1 = (normal_x_1 + normal_y_1 + normal_z_1) / 3.0;
	vec3 ambientOcclusion_1 = (AO_x_1 + AO_y_1 + AO_z_1) / 3.0;
	
	vec3 rough_total_2 = (rough_x_2 + rough_y_2 + rough_z_2)/3.0;
	vec3 normals_2 = (normal_x_2 + normal_y_2 + normal_z_2) / 3.0;
	vec3 ambientOcclusion_2 = (AO_x_2 + AO_y_2 + AO_z_2) / 3.0;
	
	ambientOcclusion_1 = clamp(ambientOcclusion_1  + ambientOffset, ambientDarkness , .8);
	ambientOcclusion_2 = clamp(ambientOcclusion_2  + ambientOffset, ambientDarkness , .8);
	
	//vec3 overlay_tex = (overlay_x + overlay_y + overlay_z)/3.0;
*/
	vec3 main_tex = texture(Main_tex, UV).rgb;
	vec3 main_tex2 = texture(Main_tex2, UV).rgb;
	
	maskTexture = smoothstep(smoothstep1, smoothstep2, MaskTextureTotal_1);

	//main_tex = main_tex * (colorOffset.rgb * colorOffsetAmount);
	
	
	
	main_tex = main_tex * (vec3(1.0) * colorOffsetAmount);
	main_tex2 = main_tex2 * (vec3(1.0) * colorOffsetAmount);
	
	//ALBEDO = mix(rough_total_1, rough_total_2, maskTexture);
	//ALBEDO = vec3(maskTexture);
	//OG
	//vec3 colorShift =  smoothstep(0.2, .5, rough_total_1) * colorOffset.rgb * colorAddingAmount;
	//vec3 generalColor_1 = main_tex * smoothstep( -.8, .7, rough_total_1) * ambientOcclusion_1;
	//vec3 generalColor_2 = main_tex * smoothstep( -.8, .7, rough_total_2) * ambientOcclusion_2;
	
	vec3 generalColor_1 = main_tex;
	vec3 generalColor_2 = main_tex2;
	
	ALBEDO = mix(generalColor_2, generalColor_1, maskTexture);
	//ALBEDO = vec3(uv_y_Mask);
	
	//vec3 normalAdjust = vec3(normalAmount, normalAmount, 1.0);
	
	//
	//NORMAL = mix(normals_2 * normalAdjust, normals_1 * normalAdjust, maskTexture);;
	
	
	//ALBEDO = main_tex * clamp((rough * 7.0 + .9), 0.0, 1.0);
	//ALBEDO = clamp(main_tex + (rough * .15), 0.0, 1.0);
	//rough *= (overlayAmount + roughOffset) *.5;
	//ROUGHNESS = clamp(rough.x, .4, 1.0 );
	ROUGHNESS = 1.0;
}
