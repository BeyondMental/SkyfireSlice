shader_type spatial;

uniform sampler2D _MainTex : source_color;
uniform sampler2D _Alpha : source_color;

void vertex() {
	// Called for every vertex the material is visible on.
}

void fragment() {

	vec3 albedo = texture(_MainTex, UV).rgb;
	vec3 alpha = texture(_Alpha, UV).rgb;
	albedo *= 1.0 - alpha.r;
	
	ALBEDO = albedo;
	
}