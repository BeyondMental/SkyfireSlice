class_name LandingZone
extends Area3D

@export var max_interact_distance: float = 16.0
@export var min_height_above: float = 1.0
@export var look_dot_threshold: float = 0.78

@onready var landing_point: Marker3D = $LandingPoint
@onready var prompt_visual: Node3D = get_node_or_null("PromptVisual")

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	set_highlighted(false)

func get_landing_world_position() -> Vector3:
	if landing_point != null:
		return landing_point.global_position
	return global_position

# Evaluates whether the flying character is near, above, and looking at this landing point
func is_valid_landing_approach(actor_pos: Vector3, cam_pos: Vector3, cam_forward: Vector3) -> bool:
	var target_pos := get_landing_world_position()

	if actor_pos.distance_to(target_pos) > max_interact_distance:
		return false
	if actor_pos.y < target_pos.y + min_height_above:
		return false

	var dir_to_pad := (target_pos - cam_pos).normalized()
	return cam_forward.normalized().dot(dir_to_pad) >= look_dot_threshold

func set_highlighted(enabled: bool) -> void:
	if prompt_visual != null:
		prompt_visual.visible = enabled

func _on_body_entered(body: Node3D) -> void:
	if body.has_method("register_landing_zone"):
		body.register_landing_zone(self)

func _on_body_exited(body: Node3D) -> void:
	if body.has_method("unregister_landing_zone"):
		body.unregister_landing_zone(self)
	set_highlighted(false)
