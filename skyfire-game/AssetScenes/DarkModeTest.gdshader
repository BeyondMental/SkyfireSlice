shader_type canvas_item;

uniform sampler2D SCREEN_TEXTURE : hint_screen_texture, filter_linear_mipmap;

uniform bool dark_mode;
uniform float contrast : hint_range(0.5, 1.0, 0.05);

void fragment() {
	vec4 screen_color = texture(SCREEN_TEXTURE, SCREEN_UV);
	vec3 gray = vec3(0.5);
	float dist = screen_color.r - gray.r;
	
	COLOR.rgb = gray + vec3(dist*contrast);
	
	if (dark_mode){
		COLOR.rgb = gray - vec3(dist*contrast);
	}
	
	//if (COLOR.r == 0.0){
	//	COLOR.rgb = vec3(1.0);
	//}
	//else{
	//	COLOR.rgb = vec3(0.0);
	//}
	
}
