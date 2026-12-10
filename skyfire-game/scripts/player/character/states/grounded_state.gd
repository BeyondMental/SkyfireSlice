class_name GroundedState
extends State

var character: PartyCharacter

func enter(_data: Dictionary = {}) -> void:
	character = owner as PartyCharacter
	character.reset_sprite_position()
	character.clear_landing_zone_highlight()

func physics_update(_delta: float) -> void:
	if not character.is_on_floor():
		transition_to(&"Falling")
		return

	if character.is_party_leader and Input.is_action_just_pressed("jump"):
		character.velocity.y = character.jump_velocity
		transition_to(&"Falling")
		return

	var move_dir := character.get_camera_relative_input()
	if move_dir != Vector3.ZERO:
		character.velocity.x = move_dir.x * character.move_speed
		character.velocity.z = move_dir.z * character.move_speed
		character.last_direction = move_dir
		character.update_directional_sprite("walk")
	else:
		character.velocity.x = move_toward(character.velocity.x, 0.0, character.move_speed)
		character.velocity.z = move_toward(character.velocity.z, 0.0, character.move_speed)
		character.update_directional_sprite("idle")

	character.move_and_slide()
