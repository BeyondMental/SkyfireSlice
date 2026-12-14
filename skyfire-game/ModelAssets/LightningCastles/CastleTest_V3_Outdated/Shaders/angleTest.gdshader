shader_type spatial;
render_mode world_vertex_coords;
render_mode cull_disabled;
render_mode unshaded;

uniform sampler2D colorGrad;

void fragment()
{
    ALBEDO = texture(colorGrad, vec2(normalize(NORMAL).x , 0)).rgb;
}
//void light() {
//	// Called for every pixel for every light affecting the material.
//	// Uncomment to replace the default light processing function with this one.
//}
