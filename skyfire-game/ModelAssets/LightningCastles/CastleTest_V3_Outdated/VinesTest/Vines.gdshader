shader_type spatial;
render_mode cull_disabled;

uniform sampler2D vine_color : source_color;
uniform sampler2D vine_normal: source_color;
uniform sampler2D vine_alpha: source_color;

void vertex() {
	// Called for every vertex the material is visible on.
}

void fragment() {
	vec4 tex_color = texture(vine_color, UV);
	vec4 tex_normal = texture(vine_normal, UV);
	vec4 tex_alpha = texture(vine_alpha, UV);
	
	ALBEDO = tex_color.rgb;
	NORMAL = -tex_normal.rgb;
	ALPHA = tex_alpha.r;
	ROUGHNESS = 1.0;
	
}

//void light() {
//	// Called for every pixel for every light affecting the material.
//	// Uncomment to replace the default light processing function with this one.
//}
