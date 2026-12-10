class_name AutoLandingState
extends State

@export var dismount_pause: float = 0.25

var character: PartyCharacter
var target_zone: LandingZone
var start_pos: Vector3
var end_pos: Vector3
var duration: float = 0.7
var elapsed: float = 0.0
var is_dismounting: bool = false
var dismount_timer: float = 0.0

func enter(data: Dictionary = {}) -> void:
	character = owner as PartyCharacter
	target_zone = data.get("zone") as LandingZone
	character.clear_landing_zone_highlight()
	character.velocity = Vector3.ZERO

	if target_zone == null:
		transition_to(&"Hover")
		return

	start_pos = character.global_position
	end_pos = target_zone.get_landing_world_position()
	var dist := start_pos.distance_to(end_pos)
	duration = clampf(dist / maxf(character.flight_speed, 1.0), 0.45, 1.4)
	elapsed = 0.0
	is_dismounting = false
	dismount_timer = 0.0

	var flat_approach := Vector3(end_pos.x - start_pos.x, 0.0, end_pos.z - start_pos.z)
	if flat_approach.length_squared() > 0.01:
		character.last_direction = flat_approach.normalized()

	if is_instance_valid(character.active_mount):
		character.active_mount.play_mount_anim(character.active_mount.anim_fly)

func physics_update(delta: float) -> void:
	if not is_dismounting:
		elapsed += delta
		var t := clampf(elapsed / duration, 0.0, 1.0)
		var eased_t := smoothstep(0.0, 1.0, t)

		var prev_pos := character.global_position
		character.global_position = start_pos.lerp(end_pos, eased_t)
		var step_vel := (character.global_position - prev_pos) / maxf(delta, 0.001)

		if is_instance_valid(character.active_mount):
			if t < 0.75:
				character.active_mount.tilt_toward_velocity(step_vel, delta)
			else:
				character.active_mount.level_out(delta)
			character.sync_rider_sprite_to_mount()

		character.update_directional_sprite("ride", "idle")

		if t >= 1.0:
			is_dismounting = true
			if is_instance_valid(character.active_mount):
				character.active_mount.play_mount_anim(character.active_mount.anim_land)
		return

	# Hold briefly for landing animation before unseating character and sending mount away
	dismount_timer += delta
	if is_instance_valid(character.active_mount):
		character.active_mount.level_out(delta)
		character.sync_rider_sprite_to_mount()

	if dismount_timer >= dismount_pause:
		character.reset_sprite_position()
		if is_instance_valid(character.active_mount):
			var cam_right := character.camera_pivot.global_transform.basis.x.normalized() if character.camera_pivot != null else Vector3.RIGHT
			character.active_mount.fly_away_and_free(cam_right)
			character.active_mount = null
		transition_to(&"Grounded")
