class_name Mount3D
extends Node3D

@export var anim_swoop_in: StringName = &"swoop_in"
@export var anim_fly: StringName = &"fly"
@export var anim_hover: StringName = &"hover"
@export var anim_land: StringName = &"land"
@export var anim_fly_away: StringName = &"fly_away"
@export var turn_bank_angle_deg: float = 22.0

@onready var visual_root: Node3D = $VisualRoot
@onready var rider_seat: Marker3D = $VisualRoot/RiderSeat
@onready var anim_player: AnimationPlayer = get_node_or_null("AnimationPlayer")

func get_rider_seat_global_pos() -> Vector3:
	if rider_seat != null:
		return rider_seat.global_position
	return global_position + Vector3(0.0, 0.6, 0.0)

func play_mount_anim(anim_name: StringName, blend: float = 0.2) -> void:
	if anim_player == null or not anim_player.has_animation(anim_name):
		return
	if anim_player.current_animation != anim_name:
		anim_player.play(anim_name, blend)

# Smoothly aligns 3D mount model along velocity vector with subtle roll on turns
func tilt_toward_velocity(vel: Vector3, delta: float) -> void:
	if visual_root == null:
		return
	var dir := vel.normalized()
	if dir.length_squared() > 0.05 and abs(dir.y) < 0.98:
		var target_xform := visual_root.global_transform.looking_at(visual_root.global_position + dir, Vector3.UP)
		var current_right := visual_root.global_transform.basis.x
		var turn_amount := clampf(current_right.dot(dir), -1.0, 1.0)
		var roll_basis := Basis(Vector3.FORWARD, turn_amount * deg_to_rad(turn_bank_angle_deg))
		visual_root.global_transform.basis = visual_root.global_transform.basis.slerp(target_xform.basis * roll_basis, 10.0 * delta)

# Levels pitch and roll while keeping horizontal heading during hover or landing
func level_out(delta: float) -> void:
	if visual_root == null:
		return
	var flat_forward := -visual_root.global_transform.basis.z
	flat_forward.y = 0.0
	if flat_forward.length_squared() < 0.001:
		flat_forward = Vector3.FORWARD
	var upright_xform := visual_root.global_transform.looking_at(visual_root.global_position + flat_forward.normalized(), Vector3.UP)
	visual_root.global_transform.basis = visual_root.global_transform.basis.slerp(upright_xform.basis, 8.0 * delta)

# Detaches mount in world space so it flies off-screen and cleans itself up
func fly_away_and_free(exit_side_dir: Vector3) -> void:
	var start_global := global_transform
	top_level = true
	global_transform = start_global

	play_mount_anim(anim_fly_away)
	var departure_dir := (exit_side_dir + Vector3(0.0, 0.85, 0.0)).normalized()
	var end_pos := global_position + departure_dir * 16.0

	if visual_root != null and abs(departure_dir.y) < 0.98:
		visual_root.look_at(visual_root.global_position + departure_dir, Vector3.UP)

	var tween := create_tween().set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(self, "global_position", end_pos, 0.75)
	tween.tween_callback(queue_free)
