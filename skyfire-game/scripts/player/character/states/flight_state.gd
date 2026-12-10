class_name FlightState
extends State

var character: PartyCharacter
var flight_time: float = 0.0

func enter(data: Dictionary = {}) -> void:
	character = owner as PartyCharacter
	flight_time = 0.0

	var start_dir := character.get_camera_forward()
	start_dir.y = 0.0
	start_dir = start_dir.normalized() if start_dir.length_squared() > 0.001 else Vector3.FORWARD

	# Launch forward right after mounting, or start smoothly from current position when leaving Hover
	if data.get("initial_boost", false):
		character.flight_target.global_position = character.global_position + (start_dir * (character.flight_leash_length * 0.65))
	else:
		character.flight_target.global_position = character.global_position

	if is_instance_valid(character.active_mount):
		character.active_mount.play_mount_anim(character.active_mount.anim_fly)

func physics_update(delta: float) -> void:
	var direction := character.get_camera_relative_input()

	if character.is_party_leader:
		if Input.is_action_pressed("jump"):
			direction.y += 1.0
		elif InputMap.has_action("crouch") and Input.is_action_pressed("crouch"):
			direction.y -= 1.0

	if direction != Vector3.ZERO:
		direction = direction.normalized()

	# Advance and clamp leash target around character
	character.flight_target.global_position += direction * character.flight_speed * delta
	var dist_to_target := character.global_position.distance_to(character.flight_target.global_position)
	if dist_to_target > character.flight_leash_length:
		var clamp_dir := character.global_position.direction_to(character.flight_target.global_position)
		character.flight_target.global_position = character.global_position + (clamp_dir * character.flight_leash_length)
		dist_to_target = character.flight_leash_length

	# Smoothly pursue leash target
	var chase_dir := character.global_position.direction_to(character.flight_target.global_position)
	var speed_pct := minf(dist_to_target / character.flight_leash_length, 1.0)
	var desired_vel := chase_dir * (character.flight_speed * speed_pct)
	character.velocity = character.velocity.lerp(desired_vel, character.flight_acceleration * delta)

	var flat_vel := Vector3(character.velocity.x, 0.0, character.velocity.z)
	if flat_vel.length_squared() > 0.25:
		character.last_direction = flat_vel.normalized()

	character.move_and_slide()

	if is_instance_valid(character.active_mount):
		character.active_mount.tilt_toward_velocity(character.velocity, delta)
		character.sync_rider_sprite_to_mount()

	character.update_directional_sprite("ride", "idle")
	flight_time += delta

	# Check for valid LandingZone interaction
	var target_zone := character.update_landing_zone_targeting()
	if target_zone != null and InputMap.has_action("interact") and Input.is_action_just_pressed("interact"):
		transition_to(&"AutoLanding", {"zone": target_zone})
		return

	# Settle into stationary HoverState when inputs release
	if flight_time > 0.2 and direction == Vector3.ZERO:
		transition_to(&"Hover")
