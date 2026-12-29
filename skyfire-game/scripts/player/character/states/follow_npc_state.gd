class_name FollowNPCState
extends State

@export var slot_spacing_back: float = 1.8
@export var slot_spacing_side: float = 1.35
@export var stop_distance: float = 0.65
@export var catchup_distance: float = 4.0
@export var catchup_speed_multiplier: float = 1.35
@export var max_leash_distance: float = 10.0
@export var path_refresh_interval: float = 0.15

var character: PartyCharacter
var _repath_timer: float = 0.0

func enter(_data: Dictionary = {}) -> void:
	character = owner as PartyCharacter
	character.reset_sprite_position()
	character.clear_landing_zone_highlight()
	_repath_timer = 0.0

func exit() -> void:
	if character != null:
		character.set_stowed_for_flight(false)

func physics_update(delta: float) -> void:
	var leader := _get_active_leader()
	if leader == null or leader == character:
		_idle_with_gravity(delta)
		return

	# Hide and disable follower collisions 
	if leader.is_in_flight_mode():
		if not character.is_stowed_for_flight:
			character.set_stowed_for_flight(true)
		return

	# Regroup onto valid ground around the leader
	if character.is_stowed_for_flight:
		character.set_stowed_for_flight(false)
		_snap_near_leader(leader)
		return

	var target_pos := _compute_formation_slot(leader)
	var dist_to_leader := character.global_position.distance_to(leader.global_position)

	# Teleport back into formation if stuck
	if dist_to_leader > max_leash_distance:
		_snap_near_leader(leader)
		return

	if not character.is_on_floor():
		character.velocity.y -= character.gravity * delta

	var flat_to_slot := Vector3(
		target_pos.x - character.global_position.x,
		0.0,
		target_pos.z - character.global_position.z
	)
	var flat_dist := flat_to_slot.length()

	if flat_dist <= stop_distance:
		character.velocity.x = move_toward(character.velocity.x, 0.0, character.move_speed)
		character.velocity.z = move_toward(character.velocity.z, 0.0, character.move_speed)
		character.move_and_slide()
		character.update_directional_sprite("idle")
		return

	var steer_dir := _get_navigation_direction(target_pos, flat_to_slot, delta)
	var desired_speed := character.move_speed
	if flat_dist > catchup_distance:
		desired_speed *= catchup_speed_multiplier

	character.velocity.x = steer_dir.x * desired_speed
	character.velocity.z = steer_dir.z * desired_speed
	character.last_direction = steer_dir

	# Hop small ledges
	if character.is_on_floor() and character.is_on_wall() and target_pos.y > character.global_position.y + 0.25:
		character.velocity.y = character.jump_velocity

	character.move_and_slide()

	if not character.is_on_floor():
		character.update_directional_sprite("jump", "idle")
	else:
		character.update_directional_sprite("walk")

func _get_active_leader() -> PartyCharacter:
	if not has_node("/root/PartyManager"):
		return null
	return get_node("/root/PartyManager").get_active_leader_node()

func _compute_formation_slot(leader: PartyCharacter) -> Vector3:
	var fwd := leader.last_direction
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length_squared() > 0.001 else Vector3.FORWARD
	var right := fwd.cross(Vector3.UP).normalized()

	var slot := maxi(1, character.formation_slot_index)
	var offset := Vector3.ZERO
	match slot:
		1:
			offset = (-fwd * slot_spacing_back) - (right * slot_spacing_side)
		2:
			offset = (-fwd * slot_spacing_back) + (right * slot_spacing_side)
		_:
			offset = -fwd * (slot_spacing_back * 1.85)

	return leader.global_position + offset

func _get_navigation_direction(target_pos: Vector3, direct_flat_vec: Vector3, delta: float) -> Vector3:
	var nav :NavigationAgent3D= character.nav_agent
	if nav != null:
		var nav_map := nav.get_navigation_map()
		if nav_map.is_valid() and NavigationServer3D.map_get_iteration_id(nav_map) > 0:
			_repath_timer -= delta
			if _repath_timer <= 0.0:
				nav.target_position = target_pos
				_repath_timer = path_refresh_interval

			if not nav.is_navigation_finished():
				var next_pt := nav.get_next_path_position()
				var step := Vector3(next_pt.x - character.global_position.x, 0.0, next_pt.z - character.global_position.z)
				if step.length_squared() > 0.001:
					return step.normalized()

	return direct_flat_vec.normalized()

func _snap_near_leader(leader: PartyCharacter) -> void:
	var desired := _compute_formation_slot(leader)
	var space := character.get_world_3d().direct_space_state
	var ray_from := desired + Vector3(0.0, 3.0, 0.0)
	var ray_to := desired + Vector3(0.0, -6.0, 0.0)

	var query := PhysicsRayQueryParameters3D.create(ray_from, ray_to)
	query.exclude = [character.get_rid(), leader.get_rid()]
	var hit: Dictionary = space.intersect_ray(query)

	if not hit.is_empty():
		var hit_pos: Vector3 = hit["position"]
		character.global_position = hit_pos + Vector3(0.0, 0.1, 0.0)
	else:
		# Stay close to leader center if landing pad is narrow
		var tight_offset := (desired - leader.global_position) * 0.3
		tight_offset.y = 0.1
		character.global_position = leader.global_position + tight_offset

	character.velocity = Vector3.ZERO

func _idle_with_gravity(delta: float) -> void:
	if not character.is_on_floor():
		character.velocity.y -= character.gravity * delta
	character.velocity.x = move_toward(character.velocity.x, 0.0, character.move_speed)
	character.velocity.z = move_toward(character.velocity.z, 0.0, character.move_speed)
	character.move_and_slide()
	character.update_directional_sprite("idle")
