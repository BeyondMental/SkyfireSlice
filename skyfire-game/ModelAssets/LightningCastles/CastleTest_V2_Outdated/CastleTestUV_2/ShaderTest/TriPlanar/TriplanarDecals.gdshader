shader_type spatial;
render_mode diffuse_toon;
//render_mode unshaded;

uniform sampler2D Main_tex: source_color, repeat_enable;
uniform sampler2D Overlay_tex: source_color, repeat_enable;
uniform sampler2D Normal_tex: source_color, repeat_enable;

uniform vec4 colorOffset : source_color;
uniform float colorOffsetAmount = 1.0;

uniform sampler2D texture_x: source_color, repeat_enable;
uniform sampler2D texture_y: source_color, repeat_enable;
uniform sampler2D texture_z: source_color, repeat_enable;
uniform float overlayAmount = 1.0;
uniform float scale = 1.0;
uniform float roughOffset= .1;
uniform float normalAmount : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec4 vertex = INV_VIEW_MATRIX * vec4(VERTEX, 1.0);
	vec3 normal = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 adjusted_normal = pow(abs(normal), vec3(1.0));//decreases the blur
	vec3 weights = adjusted_normal / (adjusted_normal.x + adjusted_normal.y + adjusted_normal.z) * 3.0;

	vec2 uv_x = vertex.zy * scale;
	vec2 uv_y = vertex.xz * scale;
	vec2 uv_z = vertex.xy * scale;

	vec3 rough_x = texture(texture_x, uv_x).rgb * weights.x;
	vec3 rough_y = texture(texture_y, uv_y).rgb * weights.y;
	vec3 rough_z = texture(texture_z, uv_z).rgb * weights.z;

	vec3 overlay_x = texture(Overlay_tex, uv_x).rgb;
	vec3 overlay_y = texture(Overlay_tex, uv_y).rgb;
	vec3 overlay_z = texture(Overlay_tex, uv_z).rgb;

	vec3 rough = (rough_x + rough_y + rough_z)/3.0;
	//vec3 overlay_tex = (overlay_x + overlay_y + overlay_z)/3.0;
	vec3 overlay_tex = texture(Overlay_tex, UV).rgb;

	vec3 main_tex = texture(Main_tex, UV).rgb;
	vec3 normal_tex = texture(Normal_tex, UV).rgb;
	vec3 normalAverage = vec3(128.0, 128.0, 128.0);

	main_tex = main_tex * (colorOffset.rgb * colorOffsetAmount);
	//vec3 overlay_tex = texture(Overlay_tex, UV).rgb * 1.1;

	ALBEDO = main_tex * clamp(rough * roughOffset, 0.6, .8) * overlay_tex; //the last of the clamp changes intensity
	
	NORMAL= normal_tex;
	
	//ALBEDO = main_tex * clamp((rough * 7.0 + .9), 0.0, 1.0);
	//ALBEDO = clamp(main_tex + (rough * .15), 0.0, 1.0);
	//rough *= (overlayAmount + roughOffset) *.5;
	//ROUGHNESS = clamp(rough.x, .4, 1.0 );
	ROUGHNESS = .8;
}
