class_name MountingState
extends State

@export var swoop_duration: float = 0.45
@export var side_spawn_distance: float = 8.0

var character: PartyCharacter
var elapsed: float = 0.0
var start_offset: Vector3
var mid_offset: Vector3

func enter(_data: Dictionary = {}) -> void:
	character = owner as PartyCharacter
	elapsed = 0.0

	# Arrest downward fall into a gentle updraft while the mount sweeps underneath
	character.velocity = Vector3(character.velocity.x * 0.25, 0.75, character.velocity.z * 0.25)

	if character.mount_scene == null:
		push_warning("PartyCharacter: mount_scene is unassigned; entering FlightState directly.")
		transition_to(&"Flight", {"initial_boost": true})
		return

	if is_instance_valid(character.active_mount):
		character.active_mount.queue_free()

	character.active_mount = character.mount_scene.instantiate() as Mount3D
	character.add_child(character.active_mount)

	# Compute camera-relative off-screen side entry curve
	var cam_basis := character.camera_pivot.global_transform.basis if character.camera_pivot != null else Basis.IDENTITY
	var cam_right := cam_basis.x.normalized()
	var cam_fwd := -cam_basis.z
	cam_fwd.y = 0.0
	cam_fwd = cam_fwd.normalized() if cam_fwd.length_squared() > 0.001 else Vector3.FORWARD

	start_offset = (-cam_right * side_spawn_distance) - (cam_fwd * 2.0) + Vector3(0.0, 1.5, 0.0)
	mid_offset = (-cam_right * 2.2) + (cam_fwd * 1.4) + Vector3(0.0, -0.4, 0.0)

	character.active_mount.position = start_offset
	character.active_mount.play_mount_anim(character.active_mount.anim_swoop_in)

func physics_update(delta: float) -> void:
	if not is_instance_valid(character.active_mount):
		transition_to(&"Flight", {"initial_boost": true})
		return

	elapsed += delta
	var t := clampf(elapsed / swoop_duration, 0.0, 1.0)
	var eased_t := smoothstep(0.0, 1.0, t)

	# Quadratic Bezier curve in character-local space so moving character never desyncs pickup
	var p0 := start_offset.lerp(mid_offset, eased_t)
	var p1 := mid_offset.lerp(Vector3.ZERO, eased_t)
	var next_pos := p0.lerp(p1, eased_t)
	var travel_vec := (next_pos - character.active_mount.position) / maxf(delta, 0.001)

	character.active_mount.position = next_pos
	character.active_mount.tilt_toward_velocity(travel_vec, delta)

	# Blend character sprite onto mount saddle over the final third of the swoop
	# Blend character sprite position and tilt onto mount saddle over the final third of the swoop
	if t >= 0.65:
		var seat_blend := remap(t, 0.65, 1.0, 0.0, 1.0)
		var base_world := character.to_global(character.sprite_default_local_pos)
		character.sprite.global_position = base_world.lerp(character.active_mount.get_rider_seat_global_pos(), seat_blend)
		if character.active_mount.visual_root != null:
			var upright_rot := character.global_transform.basis.orthonormalized()
			var mount_rot := character.active_mount.visual_root.global_transform.basis.orthonormalized()
			var blended_rot := upright_rot.slerp(mount_rot, seat_blend)
			character.sprite.global_transform.basis = blended_rot * Basis.from_scale(character.sprite_default_basis.get_scale())

	character.velocity = character.velocity.lerp(Vector3.ZERO, 5.0 * delta)
	character.move_and_slide()
	character.update_directional_sprite("ride", "idle")

	if t >= 1.0:
		character.active_mount.position = Vector3.ZERO
		character.sync_rider_sprite_to_mount()
		transition_to(&"Flight", {"initial_boost": true})
