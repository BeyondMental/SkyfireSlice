class_name FallingState
extends State

@export var min_air_time_for_jump_mount: float = 0.1

var character: PartyCharacter
var fall_timer: float = 0.0

func enter(_data: Dictionary = {}) -> void:
	character = owner as PartyCharacter
	fall_timer = 0.0

func physics_update(delta: float) -> void:
	character.velocity.y -= character.gravity * delta

	# Count fall duration once moving downward or airborne off a ledge
	if character.velocity.y <= 0.0:
		fall_timer += delta

	# Allow mid-air jump press or 3-second auto-timer to summon the mount
	if character.is_party_leader:
		var manual_trigger := fall_timer >= min_air_time_for_jump_mount and Input.is_action_just_pressed("jump")
		var auto_trigger := fall_timer >= character.auto_mount_fall_time
		if manual_trigger or auto_trigger:
			transition_to(&"Mounting")
			return

	var move_dir := character.get_camera_relative_input()
	if move_dir != Vector3.ZERO:
		character.velocity.x = move_dir.x * character.move_speed
		character.velocity.z = move_dir.z * character.move_speed
		character.last_direction = move_dir

	character.move_and_slide()
	character.update_directional_sprite("jump", "idle")

	if character.is_on_floor():
		transition_to(&"Grounded")
