shader_type spatial;
render_mode cull_disabled;

uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_disable;
uniform sampler2D normal_tex : hint_normal, filter_nearest, repeat_disable;
uniform sampler2D detail_normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;

uniform vec4 albedo_uv_rect = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec4 normal_uv_rect = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec4 modulate_color : source_color = vec4(1.0);

uniform bool has_normal_map = false;
uniform bool has_detail_normal = false;
uniform bool is_flipped_h = false;

uniform float normal_depth : hint_range(0.0, 2.0) = 1.0;
uniform float detail_normal_strength : hint_range(0.0, 1.0) = 0.25;
uniform float detail_uv_scale = 4.0;
uniform float roughness_val : hint_range(0.0, 1.0) = 0.85;
uniform float alpha_cutout : hint_range(0.0, 1.0) = 0.5;
uniform int billboard_mode : hint_enum("Disabled", "Enabled", "Y-Billboard") = 2;

void vertex() {
	NORMAL = vec3(0.0, 0.0, 1.0);
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 1.0, 0.0);

	vec3 scale = vec3(
		length(MODEL_MATRIX[0].xyz),
		length(MODEL_MATRIX[1].xyz),
		length(MODEL_MATRIX[2].xyz)
	);

	vec3 model_up = normalize(MODEL_MATRIX[1].xyz);

	// Full camera-facing billboard that rolls in screen space with the node's up vector
	if (billboard_mode == 1) {
		vec3 forward = normalize(MAIN_CAM_INV_VIEW_MATRIX[2].xyz);
		vec3 right_raw = cross(model_up, forward);
		vec3 right = length(right_raw) > 0.0001 ? normalize(right_raw) : normalize(MAIN_CAM_INV_VIEW_MATRIX[0].xyz);
		vec3 up = cross(forward, right);

		mat4 world_mat = mat4(
			vec4(right * scale.x, 0.0),
			vec4(up * scale.y, 0.0),
			vec4(forward * scale.z, 0.0),
			MODEL_MATRIX[3]
		);
		MODELVIEW_MATRIX = VIEW_MATRIX * world_mat;
		MODELVIEW_NORMAL_MATRIX = mat3(VIEW_MATRIX) * mat3(right, up, forward);
	}
	// Axis-locked billboard that pitches and banks in 3D with the mount's dorsal up vector
	else if (billboard_mode == 2) {
		vec3 up = model_up;
		vec3 cam_z = MAIN_CAM_INV_VIEW_MATRIX[2].xyz;
		vec3 right_raw = cross(up, cam_z);
		vec3 right = length(right_raw) > 0.0001 ? normalize(right_raw) : normalize(MAIN_CAM_INV_VIEW_MATRIX[0].xyz);
		vec3 forward = normalize(cross(right, up));

		mat4 world_mat = mat4(
			vec4(right * scale.x, 0.0),
			vec4(up * scale.y, 0.0),
			vec4(forward * scale.z, 0.0),
			MODEL_MATRIX[3]
		);
		MODELVIEW_MATRIX = VIEW_MATRIX * world_mat;
		MODELVIEW_NORMAL_MATRIX = mat3(VIEW_MATRIX) * mat3(right, up, forward);
	}
}

void fragment() {
	vec2 safe_size = max(albedo_uv_rect.zw, vec2(0.00001));
	vec2 local_uv = (UV - albedo_uv_rect.xy) / safe_size;

	vec4 albedo_sample = texture(albedo_tex, UV) * modulate_color;
	ALBEDO = albedo_sample.rgb;
	ALPHA = albedo_sample.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_cutout;
	ROUGHNESS = roughness_val;

	vec3 combined_normal = vec3(0.5, 0.5, 1.0);

	if (has_normal_map) {
		vec2 norm_uv = normal_uv_rect.xy + local_uv * normal_uv_rect.zw;
		combined_normal = texture(normal_tex, norm_uv).rgb;
		if (is_flipped_h) {
			combined_normal.r = 1.0 - combined_normal.r;
		}
	}

	if (has_detail_normal) {
		vec3 detail = texture(detail_normal_tex, local_uv * detail_uv_scale).rgb;
		combined_normal.xy = clamp(combined_normal.xy + (detail.xy - 0.5) * detail_normal_strength, 0.0, 1.0);
	}

	NORMAL_MAP = combined_normal;
	NORMAL_MAP_DEPTH = normal_depth;
}