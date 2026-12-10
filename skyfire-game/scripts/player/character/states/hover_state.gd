class_name HoverState
extends State

var character: PartyCharacter

func enter(_data: Dictionary = {}) -> void:
	character = owner as PartyCharacter
	if is_instance_valid(character.active_mount):
		character.active_mount.play_mount_anim(character.active_mount.anim_hover)

func physics_update(delta: float) -> void:
	# Resume active FlightState immediately if player inputs horizontal or vertical flight
	var move_dir := character.get_camera_relative_input()
	var vertical_pressed := character.is_party_leader and (
		Input.is_action_pressed("jump") or
		(InputMap.has_action("crouch") and Input.is_action_pressed("crouch"))
	)
	if move_dir != Vector3.ZERO or vertical_pressed:
		transition_to(&"Flight")
		return

	# Bleed remaining velocity smoothly to a stationary mid-air hover
	character.velocity = character.velocity.lerp(Vector3.ZERO, character.flight_acceleration * delta)
	character.flight_target.global_position = character.global_position
	character.move_and_slide()

	if is_instance_valid(character.active_mount):
		character.active_mount.level_out(delta)
		character.sync_rider_sprite_to_mount()

	character.update_directional_sprite("ride", "idle")

	# Allow triggering auto-landing while hovering and aiming down at a LandingZone
	var target_zone := character.update_landing_zone_targeting()
	if target_zone != null and InputMap.has_action("interact") and Input.is_action_just_pressed("interact"):
		transition_to(&"AutoLanding", {"zone": target_zone})
