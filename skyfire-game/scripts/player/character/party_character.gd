class_name PartyCharacter
extends CharacterBody3D

@export var character_id: StringName = &"thais"
@export var portrait_card: Texture2D
@export var is_party_leader: bool = true

@export var move_speed: float = 10.0
@export var jump_velocity: float = 4.5
@export var mouse_sensitivity: float = 0.003

@export var mount_scene: PackedScene
@export var auto_mount_fall_time: float = 3.0
@export var flight_speed: float = 30.0
@export var flight_acceleration: float = 6.5
@export var flight_leash_length: float = 4.5

@onready var camera_rig_socket: Marker3D = $CameraRigSocket
@onready var camera_pivot: Node3D = get_node_or_null("CameraRigSocket/CameraPivot")
@onready var spring_arm: SpringArm3D = get_node_or_null("CameraRigSocket/CameraPivot/SpringArm3D")
@onready var sprite: AnimatedSprite3D = $AnimatedSprite3D
@onready var flight_target: Marker3D = $FlightTarget
@onready var state_machine: StateMachine = $StateMachine
@onready var nav_agent: NavigationAgent3D = get_node_or_null("NavigationAgent3D")

@onready var combat_attributes: CombatAttributes = get_node_or_null("CombatAttributes")
@onready var spells: SpellContainer = get_node_or_null("Spells")

var sprite_default_basis: Basis
var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var last_direction: Vector3 = Vector3.FORWARD
var sprite_default_local_pos: Vector3
var active_mount: Mount3D
var camera_control_enabled: bool = true
var nearby_landing_zones: Array[LandingZone] = []
var highlighted_zone: LandingZone
var formation_slot_index: int = 0
var is_stowed_for_flight: bool = false
var _default_collision_layer: int = 1
var _default_collision_mask: int = 1
var _cam_transition_tween: Tween

func _ready() -> void:
	sprite_default_local_pos = sprite.position
	sprite_default_basis = sprite.transform.basis
	# Detach flight_target transform from character motion so leash clamping works in world space
	flight_target.top_level = true
	flight_target.global_position = global_position

	if is_party_leader:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		
	_default_collision_layer = collision_layer
	_default_collision_mask = collision_mask
	if has_node("/root/PartyManager"):
		get_node("/root/PartyManager").register_character_node(self)

func _unhandled_input(event: InputEvent) -> void:
	if not is_party_leader or not camera_control_enabled:
		return

	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and camera_pivot != null:
		camera_pivot.rotate_y(-event.relative.x * mouse_sensitivity)
		if spring_arm != null:
			spring_arm.rotate_x(-event.relative.y * mouse_sensitivity)
			spring_arm.rotation.x = clampf(spring_arm.rotation.x, deg_to_rad(-65.0), deg_to_rad(65.0))

	if event.is_action_pressed("ui_cancel"):
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		else:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	state_machine.handle_input(event)

func _process(delta: float) -> void:
	state_machine.update(delta)

func _physics_process(delta: float) -> void:
	state_machine.physics_update(delta)

# Computes flat world-space movement vector relative to the active camera pivot
func get_camera_relative_input() -> Vector3:
	if not is_party_leader:
		return Vector3.ZERO
	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if input_dir == Vector2.ZERO:
		return Vector3.ZERO

	var basis_ref := camera_pivot.global_transform.basis if camera_pivot != null else global_transform.basis
	var dir := basis_ref * Vector3(input_dir.x, 0.0, input_dir.y)
	dir.y = 0.0
	return dir.normalized()

func get_camera_forward() -> Vector3:
	if spring_arm != null:
		return -spring_arm.global_transform.basis.z.normalized()
	if camera_pivot != null:
		return -camera_pivot.global_transform.basis.z.normalized()
	var active_cam := get_viewport().get_camera_3d()
	if active_cam != null:
		return -active_cam.global_transform.basis.z.normalized()
	return Vector3.FORWARD

func get_camera_position() -> Vector3:
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		return cam.global_position
	return global_position + Vector3(0.0, 2.0, 0.0)

# Updates directional 2.5D sprite animation and falls back to idle/walk if custom state anims are absent
func update_directional_sprite(action_name: String, fallback_action: String = "idle") -> void:
	var cam_forward := get_camera_forward()
	var cam_vec := Vector2(cam_forward.x, cam_forward.z)
	var char_vec := Vector2(last_direction.x, last_direction.z)
	if char_vec.length_squared() < 0.001:
		char_vec = Vector2(0.0, -1.0)

	var angle_diff := rad_to_deg(cam_vec.angle_to(char_vec))
	var orientation := "front"

	if absf(angle_diff) < 35.0:
		orientation = "back"
	elif absf(angle_diff) > 165.0:
		orientation = "front"
	elif angle_diff > 0.0:
		orientation = "right"
	else:
		orientation = "left"

	if orientation == "left":
		if !sprite.sprite_frames.has_animation(action_name + "_left"):
			sprite.flip_h = true
			orientation = "right"
	else:
		sprite.flip_h = false

	if sprite.sprite_frames == null:
		return

	var target_anim := action_name + "_" + orientation
	var backup_anim := fallback_action + "_" + orientation
	if sprite.sprite_frames.has_animation(target_anim):
		sprite.play(target_anim)
	elif sprite.sprite_frames.has_animation(backup_anim):
		sprite.play(backup_anim)

func sync_rider_sprite_to_mount() -> void:
	if not is_instance_valid(active_mount):
		return
	sprite.global_position = active_mount.get_rider_seat_global_pos()
	if active_mount.visual_root != null:
		var mount_rot := active_mount.visual_root.global_transform.basis.orthonormalized()
		sprite.global_transform.basis = mount_rot * Basis.from_scale(sprite_default_basis.get_scale())

func reset_sprite_position() -> void:
	sprite.position = sprite_default_local_pos
	sprite.transform.basis = sprite_default_basis

func register_landing_zone(zone: LandingZone) -> void:
	if not nearby_landing_zones.has(zone):
		nearby_landing_zones.append(zone)

func unregister_landing_zone(zone: LandingZone) -> void:
	nearby_landing_zones.erase(zone)
	if highlighted_zone == zone:
		highlighted_zone.set_highlighted(false)
		highlighted_zone = null

# Finds the closest valid LandingZone the player is near, above, and looking at
func update_landing_zone_targeting() -> LandingZone:
	var cam_pos := get_camera_position()
	var cam_fwd := get_camera_forward()
	var best_zone: LandingZone = null
	var best_dist := INF

	for zone in nearby_landing_zones:
		if not is_instance_valid(zone):
			continue
		if zone.is_valid_landing_approach(global_position, cam_pos, cam_fwd):
			var d := global_position.distance_to(zone.get_landing_world_position())
			if d < best_dist:
				best_dist = d
				best_zone = zone

	if highlighted_zone != best_zone:
		if is_instance_valid(highlighted_zone):
			highlighted_zone.set_highlighted(false)
		highlighted_zone = best_zone
		if is_instance_valid(highlighted_zone):
			highlighted_zone.set_highlighted(true)

	return best_zone

func clear_landing_zone_highlight() -> void:
	if is_instance_valid(highlighted_zone):
		highlighted_zone.set_highlighted(false)
	highlighted_zone = null
	
func is_in_flight_mode() -> bool:
	if state_machine == null or state_machine.current_state == null:
		return false
	var st_name := state_machine.current_state.name.to_lower()
	return st_name in ["mounting", "flight", "hover", "autolanding"]

func attach_camera_rig(rig_pivot: Node3D, smooth_transition: bool = true) -> void:
	if rig_pivot == null or camera_rig_socket == null:
		return
	if _cam_transition_tween != null and _cam_transition_tween.is_valid():
		_cam_transition_tween.kill()

	if rig_pivot.get_parent() != camera_rig_socket:
		if rig_pivot.get_parent() == null:
			camera_rig_socket.add_child(rig_pivot)
		else:
			rig_pivot.reparent(camera_rig_socket, true)

	# Keep world yaw only; pitch remains on SpringArm3D
	rig_pivot.rotation.x = 0.0
	rig_pivot.rotation.z = 0.0
	camera_pivot = rig_pivot
	spring_arm = rig_pivot.get_node_or_null("SpringArm3D") as SpringArm3D

	var cam := rig_pivot.find_child("*Camera3D*", true, false) as Camera3D
	if cam == null and spring_arm != null:
		for child in spring_arm.get_children():
			if child is Camera3D:
				cam = child
				break
	if cam != null:
		cam.make_current()

	if smooth_transition and rig_pivot.position.length_squared() > 0.001:
		_cam_transition_tween = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		_cam_transition_tween.tween_property(rig_pivot, "position", Vector3.ZERO, 0.22)
	else:
		rig_pivot.position = Vector3.ZERO

func detach_camera_rig() -> Node3D:
	if _cam_transition_tween != null and _cam_transition_tween.is_valid():
		_cam_transition_tween.kill()
	var rig := camera_pivot
	camera_pivot = null
	spring_arm = null
	return rig

func set_stowed_for_flight(stowed: bool) -> void:
	if is_stowed_for_flight == stowed:
		return
	is_stowed_for_flight = stowed
	visible = not stowed
	velocity = Vector3.ZERO
	collision_layer = 0 if stowed else _default_collision_layer
	collision_mask = 0 if stowed else _default_collision_mask

func apply_party_role(make_leader: bool, slot_idx: int = 0) -> void:
	is_party_leader = make_leader
	formation_slot_index = slot_idx
	set_stowed_for_flight(false)

	if state_machine == null:
		return
	if make_leader:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		state_machine.force_state(&"Grounded")
	else:
		state_machine.force_state(&"FollowNPC")
