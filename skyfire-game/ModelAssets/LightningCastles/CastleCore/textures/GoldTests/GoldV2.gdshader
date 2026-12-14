shader_type spatial;

uniform vec4 colorOffset : source_color;
uniform float colorOffsetAmount = 1.0;

uniform sampler2D Main_tex: source_color, repeat_enable;
//uniform sampler2D Normal_tex: source_color, repeat_enable;
uniform sampler2D Roughness_tex: source_color, repeat_enable;
uniform sampler2D Metallic_tex: source_color, repeat_enable;
uniform sampler2D AO_tex: source_color, repeat_enable;
uniform sampler2D Normal_tex: source_color, repeat_enable;
uniform float texScaleVar = 1.0;
uniform float AOIntensity = 1.0;
uniform float RoughIntensity = 1.0;

void vertex() {
}

void fragment() {
	// Use the local normal passed from the vertex shader
	
	vec2 texScale = vec2(texScaleVar);
	
	vec3 albedo = texture(Main_tex, UV * texScale).rgb;
	float rough= texture(Roughness_tex, UV* texScale).r;
	float metal = texture(Metallic_tex, UV* texScale).r;
	float ao = texture(AO_tex, UV* texScale).r;
	vec3 normal = texture(Normal_tex, UV* texScale).rgb;
 	//main_tex * (colorOffset.rgb * colorOffsetAmount);
	ALBEDO = albedo ;//* (colorOffset.rgb * colorOffsetAmount);
	ROUGHNESS = rough * RoughIntensity;
	METALLIC = metal;
	AO = pow(ao, AOIntensity);
	NORMAL_MAP = normal;
	//ALBEDO = NORMAL_MAP;

	
}