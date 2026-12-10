@tool
class_name NormalAnimatedSprite3D
extends AnimatedSprite3D

@export var normal_anim_suffix: String = "_normal"
@export var detail_normal_texture: Texture2D:
	set(value):
		detail_normal_texture = value
		_sync_static_uniforms()

var _shader_mat: ShaderMaterial
var _last_flip_h: bool = false
var _last_billboard: BaseMaterial3D.BillboardMode = BaseMaterial3D.BILLBOARD_DISABLED
var _last_modulate: Color = Color.WHITE

func _ready() -> void:
	# Duplicate material at runtime so multiple party members do not overwrite each other's frames
	if not Engine.is_editor_hint() and material_override is ShaderMaterial:
		material_override = material_override.duplicate()

	_shader_mat = material_override as ShaderMaterial
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED

	if not frame_changed.is_connected(_sync_frame_textures):
		frame_changed.connect(_sync_frame_textures)
	if not animation_changed.is_connected(_sync_frame_textures):
		animation_changed.connect(_sync_frame_textures)

	_sync_static_uniforms()
	_sync_frame_textures()

func _process(_delta: float) -> void:
	if _shader_mat == null:
		_shader_mat = material_override as ShaderMaterial
		if _shader_mat == null:
			return

	# Catch property changes that do not emit frame_changed
	if flip_h != _last_flip_h or billboard != _last_billboard or modulate != _last_modulate:
		_sync_static_uniforms()

func _sync_static_uniforms() -> void:
	if _shader_mat == null:
		return
	_last_flip_h = flip_h
	_last_billboard = billboard
	_last_modulate = modulate

	_shader_mat.set_shader_parameter("is_flipped_h", flip_h)
	_shader_mat.set_shader_parameter("billboard_mode", int(billboard))
	_shader_mat.set_shader_parameter("modulate_color", modulate)
	_shader_mat.set_shader_parameter("has_detail_normal", detail_normal_texture != null)
	if detail_normal_texture != null:
		_shader_mat.set_shader_parameter("detail_normal_tex", detail_normal_texture)

func _sync_frame_textures() -> void:
	if _shader_mat == null or sprite_frames == null:
		return
	if not sprite_frames.has_animation(animation):
		return
	if sprite_frames.get_frame_count(animation) == 0:
		return

	var albedo_frame: Texture2D = sprite_frames.get_frame_texture(animation, frame)
	if albedo_frame == null:
		return

	# Extract underlying texture and normalized UV region if using AtlasTexture frames
	var albedo_source: Texture2D = albedo_frame
	var albedo_rect := Vector4(0.0, 0.0, 1.0, 1.0)
	if albedo_frame is AtlasTexture and albedo_frame.atlas != null:
		albedo_source = albedo_frame.atlas
		var atlas_size: Vector2 = albedo_source.get_size()
		albedo_rect = Vector4(
			albedo_frame.region.position.x / atlas_size.x,
			albedo_frame.region.position.y / atlas_size.y,
			albedo_frame.region.size.x / atlas_size.x,
			albedo_frame.region.size.y / atlas_size.y
		)

	_shader_mat.set_shader_parameter("albedo_tex", albedo_source)
	_shader_mat.set_shader_parameter("albedo_uv_rect", albedo_rect)

	# Look up matching normal animation frame if present
	var normal_anim := StringName(String(animation) + normal_anim_suffix)
	if sprite_frames.has_animation(normal_anim) and frame < sprite_frames.get_frame_count(normal_anim):
		var norm_frame: Texture2D = sprite_frames.get_frame_texture(normal_anim, frame)
		if norm_frame != null:
			var norm_source: Texture2D = norm_frame
			var norm_rect := Vector4(0.0, 0.0, 1.0, 1.0)
			if norm_frame is AtlasTexture and norm_frame.atlas != null:
				norm_source = norm_frame.atlas
				var norm_size: Vector2 = norm_source.get_size()
				norm_rect = Vector4(
					norm_frame.region.position.x / norm_size.x,
					norm_frame.region.position.y / norm_size.y,
					norm_frame.region.size.x / norm_size.x,
					norm_frame.region.size.y / norm_size.y
				)
			_shader_mat.set_shader_parameter("has_normal_map", true)
			_shader_mat.set_shader_parameter("normal_tex", norm_source)
			_shader_mat.set_shader_parameter("normal_uv_rect", norm_rect)
			return

	_shader_mat.set_shader_parameter("has_normal_map", false)
