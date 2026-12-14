shader_type spatial;
//render_mode unshaded;

uniform sampler2D albedo : source_color;


uniform sampler2D experimentRGBA : source_color;
uniform vec3 waterColor : source_color;

uniform float normal_intensity = 0.1;

uniform sampler2D noise;
uniform float distortion_intensity = 0.1;

uniform vec2 tiling = vec2(1.0, 1.0);
uniform vec2 offset;

uniform vec2 distortion_tiling = vec2(1.0, 1.0);
uniform vec2 distortion_offset;

uniform sampler2D gradientEdges;

void vertex() {
	//UV = UV * tiling + offset * TIME * 2.0;
	//vec2 distortedUV = UV * tiling + offset * TIME * 2.0;
}

void fragment() {
	vec2 base_uv =  UV * tiling + offset * TIME * 2.0;
	//vec2 base_uv2 =  UV * tiling + offset * 2.0;
	vec2 base_uv3 = UV;
	
	vec2 noise_uv = UV * distortion_tiling + distortion_offset * TIME;
	//vec2 noise_uv2 = UV * distortion_tiling + distortion_offset;
	vec2 noise_uv3 = UV * distortion_tiling + distortion_offset * TIME;
	
	float noise_tex = texture(noise, noise_uv).r;
	//float noise_tex2 = texture(noise, noise_uv2).r;
	float noise_tex3 = texture(noise, noise_uv3).r;
	
	vec2 distortion_uv = base_uv + noise_tex * .8 * distortion_intensity;
	vec2 distortion_uv2 = base_uv + noise_tex * .3 * distortion_intensity;
	//vec2 distortion_uv3 = base_uv3 + noise_tex3 * .3 * distortion_intensity;
	//need to have the distortion map distort but the UV's stay in place
	//like the lines = distortion map
	vec2 solidNoDistortion = base_uv3 + noise_tex3 * distortion_intensity;
	//vec2 solidNoDistortion = base_uv3 + noise_tex3 * 1.8 * distortion_intensity;
	/**/
	float texR = texture(experimentRGBA, distortion_uv).g * .1;//this splits the RGB material
	//float texG = texture(experimentRGBA, distortion_uv).g;
	float texB = texture(experimentRGBA, -UV).b;
	
	vec4 added_lines = texture(gradientEdges, solidNoDistortion.yx);
	
	//texG = clamp(texB * texB + .1, 0.0, 1.0);
	texB = clamp(added_lines.r * 3.0 + .1, 0.2, 1.0);
	//float total = experimentRGBA;a
	
	vec4 albedo_tex = texture(albedo, distortion_uv);
	//vec4 experimental_tex = texture(experimentRGBA, distortion_uv);
	albedo_tex *= COLOR;
	//takes the water color... color
	albedo_tex = vec4(waterColor, 1.0); 
	albedo_tex += texR;//adds the texR
	
	vec3 allRGB =  pow(albedo_tex.rgb , vec3(2.0));//combines the albedos
	
	ALBEDO = allRGB + added_lines.r;//this adds the added lines
	//remember. for fucks sake remember. SET A DEFAULT FOR OFFSETS
	//WASTED AN HOUR ON THIS BULLSHIT. it's in the distortion offset
	// F U C K
	//ALBEDO =  added_lines.rgb * added_lines.rgb;
	
	vec3 fixedTexB = vec3(texB * 2.0 - .3);
	
	vec3 exG = texture(experimentRGBA, distortion_uv2).rgb;
	
	//NORMAL = vec3(0.4 * normal_intensity, exG.g * fixedTexB.r * normal_intensity , 0.9);
	//tasks | get white highlights | get color instead of godot stuff | get normal
	
	//ALBEDO = added_lines.rgb;
}

