shader_type spatial;

//uniform sampler2D Main_tex: source_color, repeat_enable;
//uniform vec4 texture_color : source_color;
//uniform sampler2D Overlay_tex: source_color, repeat_enable;
uniform sampler2D drawnOverlay_tex: source_color, repeat_enable;

uniform sampler2D Painting: source_color;

uniform sampler2D OverlayTexture: source_color, repeat_enable;
//uniform sampler2D texture_y: source_color, repeat_enable;
//uniform sampler2D texture_z: source_color, repeat_enable;
//uniform float overlayAmount = 1.0;
uniform float scale = .10;
uniform float roughOffset = .5;

void fragment() {
	vec4 vertex = INV_VIEW_MATRIX * vec4(VERTEX, 1.0);
	vec3 normal = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 adjusted_normal = pow(abs(normal), vec3(1.0));//decreases the blur
	vec3 weights = adjusted_normal / (adjusted_normal.x + adjusted_normal.y + adjusted_normal.z) * 3.0;

	vec2 uv_x = vertex.zy * scale;
	vec2 uv_y = vertex.xz * scale;
	vec2 uv_z = vertex.xy * scale;

	vec3 rough_x = texture(OverlayTexture, uv_x).rgb * weights.x;
	vec3 rough_y = texture(OverlayTexture, uv_y).rgb * weights.y;
	vec3 rough_z = texture(OverlayTexture, uv_z).rgb * weights.z;
	
	vec3 drawnOverlay = texture(drawnOverlay_tex, UV).rgb;
	
	vec3 modelPainting = texture(Painting, UV - (rough_z.r * .01)).rgb;
	//vec3 overlay_x = texture(Overlay_tex, uv_x).rgb;
	//vec3 overlay_y = texture(Overlay_tex, uv_y).rgb;
	//vec3 overlay_z = texture(Overlay_tex, uv_z).rgb;

	vec3 rough = (rough_x + rough_y + rough_z)/3.0;
	//vec3 overlay_tex = (overlay_x + overlay_y + overlay_z)/3.0;

	//vec3 main_tex = texture(Main_tex, UV).rgb;
	//vec3 overlay_tex = texture(Overlay_tex, UV).rgb * 1.1;
	ALBEDO = modelPainting * (pow(clamp((rough + roughOffset).r, 0.2, .9), 2.0) + .3);
	//ALBEDO = texture_color.rgb * clamp((rough + roughOffset), 0.6, .9) * drawnOverlay;
	//ALBEDO = main_tex * clamp((rough * 7.0 + .9), 0.0, 1.0);
	//ALBEDO = clamp(main_tex + (rough * .15), 0.0, 1.0);
	//rough *= (overlayAmount + roughOffset) *.5;
	//ROUGHNESS = clamp(rough.x, .4, 1.0 );
	ROUGHNESS = 1.0;
}
