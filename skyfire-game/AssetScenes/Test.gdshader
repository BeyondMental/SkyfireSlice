shader_type canvas_item;

uniform float blue_Amount : hint_range(0.0, 1.0, 0.1); //min, max, steps
uniform vec4 new_color : source_color;

void fragment() {
	//vec3 new_color = vec3(1.0, 0.0, blue_Amount);
	//COLOR.rbg = new_color;
	COLOR.rbg = new_color.rbg;
	//COLOR.r = new_color.r;
	//COLOR.g = new_color.g;
	//COLOR.b = new_color.b;
}


