@tool
class_name FloatingIsland
extends StaticBody3D

@export var regenerate_island: bool = false:
	set(value):
		if value:
			generate_island()
		regenerate_island = false

@export var randomize_top_scene: bool = false:
	set(value):
		if value:
			structure_seed = RandomNumberGenerator.new().randi()
			generate_structures_and_decorations()
		randomize_top_scene = false

@export var refresh_decorations: bool = false:
	set(value):
		if value:
			_dirty_decorations = true
		refresh_decorations = false

@export var lock_mesh: bool = false:
	set(value):
		lock_mesh = value
		notify_property_list_changed()
		if not lock_mesh:
			_request_generate()

@export var _cached_rock_points: Array = []
@export var _cached_grass_grid: Array = []
@export var _cached_edge_radii: PackedFloat32Array = PackedFloat32Array()

@export_group("Materials")
@export var grass_material: Material:
	set(value): grass_material = value; _request_generate()
@export var rock_material: Material:
	set(value): rock_material = value; _request_generate()

@export_group("Island Dimensions")
@export_range(1.0, 200.0, 0.1) var island_radius: float = 10.0:
	set(value): island_radius = value; _request_generate()
@export_range(1.0, 200.0, 0.1) var island_height: float = 12.0:
	set(value): island_height = value; _request_generate()
@export_range(0.1, 5.0, 0.1) var grass_thickness: float = 1.0:
	set(value): grass_thickness = value; _request_generate()
@export_range(0.0, 5.0, 0.1) var overhang_width: float = 1.5:
	set(value): overhang_width = value; _request_generate()
@export_range(0.1, 3.0, 0.1) var overhang_jitter: float = 0.5:
	set(value): overhang_jitter = value; _request_generate()

@export var vertical_profile: Curve:
	set(value):
		_disconnect_curve(vertical_profile)
		vertical_profile = value
		_connect_curve(vertical_profile)
		_request_generate()

@export var shape_curve: Curve:
	set(value):
		_disconnect_curve(shape_curve)
		shape_curve = value
		_connect_curve(shape_curve)
		_request_generate()

@export_range(0.0, 10.0, 0.1) var skew_strength: float = 4.0:
	set(value): skew_strength = value; _request_generate()

@export_group("Noise & Detail")
@export_range(0.0, 50.0, 0.05) var noise_strength: float = 2.0:
	set(value): noise_strength = value; _request_generate()
@export_range(0.01, 1.0, 0.01) var noise_scale: float = 0.15:
	set(value): noise_scale = value; _request_generate()
@export var noise_seed: int = 0:
	set(value): noise_seed = value; _request_generate()
@export_range(0.0, 20.0, 0.1) var grass_bump_strength: float = 1.5:
	set(value): grass_bump_strength = value; _request_generate()
@export_range(0.1, 25.0, 0.1) var grass_noise_scale: float = 20.0:
	set(value): grass_noise_scale = value; _request_generate()

@export_group("Top Topology")
@export var top_topology: IslandConstructionGroup.TopTopology = IslandConstructionGroup.TopTopology.NATURAL_HILLS:
	set(value): top_topology = value; _request_generate()
@export_range(2, 8, 1) var terrace_steps: int = 3:
	set(value): terrace_steps = value; _request_generate()
@export_range(0.1, 0.95, 0.05) var plateau_flat_ratio: float = 0.65:
	set(value): plateau_flat_ratio = value; _request_generate()

@export_group("Mesh Resolution")
@export_range(8, 128, 1) var radial_segments: int = 64:
	set(value): radial_segments = value; _request_generate()
@export_range(4, 64, 1) var vertical_rings: int = 24:
	set(value): vertical_rings = value; _request_generate()
@export_range(1, 32, 1) var grass_rings: int = 5:
	set(value): grass_rings = value; _request_generate()

@export_group("Island Construction")
@export var enable_construction: bool = false:
	set(value):
		enable_construction = value
		notify_property_list_changed()
		_dirty_structures = true
@export var construction_label: String = "Uninhabited":
	set(value):
		construction_label = value
		_update_island_badge()
@export var construction_group: IslandConstructionGroup:
	set(value):
		construction_group = value
		if construction_group and not construction_group.group_label.is_empty():
			construction_label = construction_group.group_label
		_dirty_structures = true
@export var excluded_scenes: PackedStringArray = []:
	set(value): excluded_scenes = value; _dirty_structures = true
@export var structure_seed: int = 777:
	set(value): structure_seed = value; _dirty_structures = true
@export_range(0, 100, 1) var max_structures_override: int = 0:
	set(value): max_structures_override = value; _dirty_structures = true
@export var mask_grass_under_structures: bool = true:
	set(value): mask_grass_under_structures = value; _dirty_decorations = true
@export var show_editor_labels: bool = false:
	set(value): show_editor_labels = value; _dirty_structures = true

@export_group("Rock Decorations")
@export var rock_decorations: Array[Mesh] = []:
	set(value): rock_decorations = value; _dirty_decorations = true
@export_range(0, 500, 1) var decoration_count: int = 50:
	set(value): decoration_count = value; _dirty_decorations = true
@export_range(0.1, 5.0, 0.1) var min_scale: float = 0.5:
	set(value): min_scale = value; _dirty_decorations = true
@export_range(0.1, 5.0, 0.1) var max_scale: float = 1.5:
	set(value): max_scale = value; _dirty_decorations = true

@export_group("Grass Decorations")
@export var grass_mesh: Mesh:
	set(value): grass_mesh = value; _dirty_decorations = true
@export var grass_mesh_material: Material:
	set(value): grass_mesh_material = value; _dirty_decorations = true
@export_range(0, 20, 1) var grass_per_quad: int = 3:
	set(value): grass_per_quad = value; _dirty_decorations = true
@export var detect_overhead_models: bool = true:
	set(value): detect_overhead_models = value; _dirty_decorations = true
@export_flags_3d_physics var obstacle_collision_mask: int = 1:
	set(value): obstacle_collision_mask = value; _dirty_decorations = true

@export_group("Grass Masking")
@export var grass_mask_texture: Texture2D:
	set(value): grass_mask_texture = value; _dirty_decorations = true
@export_subgroup("Vertex Painting Mask")
@export var use_vertex_color_mask: bool = true:
	set(value): use_vertex_color_mask = value; _dirty_decorations = true
@export_range(0.0, 1.0, 0.05) var mask_threshold: float = 0.2:
	set(value): mask_threshold = value; _dirty_decorations = true

var _noise: FastNoiseLite
var _dirty: bool = false
var _dirty_structures: bool = false
var _dirty_decorations: bool = false
var _placed_footprints: Array[Dictionary] = []

const MESH_NAME := "IslandMesh"
const COLLISION_NAME := "IslandCol"
const STRUCTURES_NAME := "Structures"
const DECOR_NAME := "Decorations"
const BADGE_NAME := "IslandTypeLabel"

func _validate_property(property: Dictionary) -> void:
	if property.name in ["_cached_rock_points", "_cached_grass_grid", "_cached_edge_radii"]:
		property.usage = PROPERTY_USAGE_NO_EDITOR | PROPERTY_USAGE_STORAGE

	if lock_mesh:
		var hidden_props := [
			"grass_material", "rock_material", "island_radius", "island_height",
			"grass_thickness", "overhang_width", "overhang_jitter", "vertical_profile",
			"shape_curve", "skew_strength", "noise_strength", "noise_scale", "noise_seed",
			"radial_segments", "vertical_rings", "grass_rings", "grass_bump_strength",
			"grass_noise_scale", "top_topology", "terrace_steps", "plateau_flat_ratio"
		]
		if property.name in hidden_props:
			property.usage = PROPERTY_USAGE_NO_EDITOR | PROPERTY_USAGE_STORAGE

func _ready() -> void:
	set_process(Engine.is_editor_hint())
	var mi := get_node_or_null(MESH_NAME) as MeshInstance3D
	if mi == null or mi.mesh == null:
		call_deferred("generate_island")

func _process(_delta: float) -> void:
	if not Engine.is_editor_hint():
		return
	if _dirty:
		_dirty = false
		_dirty_structures = false
		_dirty_decorations = false
		generate_island()
	elif _dirty_structures:
		_dirty_structures = false
		_dirty_decorations = false
		generate_structures_and_decorations()
	elif _dirty_decorations:
		_dirty_decorations = false
		generate_decorations()

func _request_generate() -> void:
	if not lock_mesh:
		_dirty = true

func _connect_curve(c: Curve) -> void:
	if c and not c.changed.is_connected(_request_generate):
		c.changed.connect(_request_generate)

func _disconnect_curve(c: Curve) -> void:
	if c and c.changed.is_connected(_request_generate):
		c.changed.disconnect(_request_generate)

func _ensure_noise() -> void:
	if not _noise:
		_noise = FastNoiseLite.new()
		_noise.noise_type = FastNoiseLite.TYPE_PERLIN
		_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
		_noise.fractal_octaves = 3
	_noise.seed = noise_seed
	_noise.frequency = noise_scale * (10.0 / maxf(island_radius, 0.1))

func _ensure_child(node_name: String, type_script: Variant) -> Node:
	if has_node(node_name):
		return get_node(node_name)
	var n: Node = type_script.new()
	n.name = node_name
	add_child(n)
	_assign_editor_owner(n)
	return n

func _assign_editor_owner(node: Node) -> void:
	if Engine.is_editor_hint() and is_inside_tree():
		var root := get_tree().edited_scene_root
		if root and node != root:
			node.owner = root

func _clear_children_immediate(parent: Node) -> void:
	for i in range(parent.get_child_count() - 1, -1, -1):
		var child := parent.get_child(i)
		parent.remove_child(child)
		child.queue_free()

func sample_perimeter_radius_at_angle(angle: float) -> float:
	_ensure_noise()
	var wrapped := fposmod(angle, TAU)
	var angle_ratio := wrapped / TAU
	var dir := Vector3(cos(wrapped), 0.0, sin(wrapped))
	var shape_mult := shape_curve.sample(angle_ratio) * 2.0 if shape_curve else 1.0
	var base_r := island_radius * shape_mult
	var n_val := _noise.get_noise_2d(dir.x * island_radius, dir.z * island_radius)
	return maxf(0.5, base_r + (n_val * noise_strength))

func sample_top_height(x: float, z: float, ring_ratio: float = -1.0) -> float:
	_ensure_noise()
	if ring_ratio < 0.0:
		var dist := Vector2(x, z).length()
		var angle := atan2(z, x)
		var max_r := sample_perimeter_radius_at_angle(angle)
		ring_ratio = clampf(dist / maxf(max_r, 0.001), 0.0, 1.0)

	var nx := x * grass_noise_scale
	var nz := z * grass_noise_scale
	var n_raw := _noise.get_noise_2d(nx, nz)
	var rim_taper := 1.0 - smoothstep(0.82, 1.0, ring_ratio)

	match top_topology:
		IslandConstructionGroup.TopTopology.NATURAL_HILLS:
			return n_raw * grass_bump_strength * (1.0 - ring_ratio)

		IslandConstructionGroup.TopTopology.FLAT_PLATEAU:
			var flat_blend := smoothstep(plateau_flat_ratio * 0.7, plateau_flat_ratio, ring_ratio)
			var micro := n_raw * 0.12 * grass_bump_strength
			var rim_noise := n_raw * grass_bump_strength * flat_blend * rim_taper
			return micro * (1.0 - flat_blend) + rim_noise

		IslandConstructionGroup.TopTopology.TERRACED:
			var radial_elevation := (1.0 - ring_ratio) + (n_raw * 0.25)
			var steps := float(maxi(terrace_steps, 2))
			var stepped := floorf(clampf(radial_elevation, 0.0, 1.0) * steps) / steps
			return stepped * grass_bump_strength * rim_taper

		IslandConstructionGroup.TopTopology.CRATER_BASIN:
			var bowl := -cos(clampf(ring_ratio / 0.8, 0.0, 1.0) * PI) * 0.5 - 0.5
			var rim_ridge := sin(clampf(ring_ratio, 0.0, 1.0) * PI) * 0.35
			return (bowl + rim_ridge + n_raw * 0.2) * grass_bump_strength * rim_taper

		IslandConstructionGroup.TopTopology.CROWN_PEAK:
			var mound := pow(1.0 - clampf(ring_ratio, 0.0, 1.0), 1.6)
			return (mound + n_raw * 0.22) * grass_bump_strength * rim_taper

		IslandConstructionGroup.TopTopology.SHATTERED_TILT:
			var tilt_dir_x := _noise.get_noise_2d(910.0, -310.0)
			var tilt_dir_z := _noise.get_noise_2d(-310.0, 910.0)
			var tilt := ((x * tilt_dir_x + z * tilt_dir_z) / maxf(island_radius, 1.0)) * grass_bump_strength * 0.8
			var jagged := absf(n_raw) * -grass_bump_strength * 0.75
			return (tilt + jagged) * rim_taper

	return 0.0

func sample_top_normal(x: float, z: float) -> Vector3:
	var eps := 0.25
	var hL := sample_top_height(x - eps, z)
	var hR := sample_top_height(x + eps, z)
	var hD := sample_top_height(x, z - eps)
	var hU := sample_top_height(x, z + eps)
	return Vector3(hL - hR, 2.0 * eps, hD - hU).normalized()

func generate_island() -> void:
	_ensure_noise()

	var mesh_instance := _ensure_child(MESH_NAME, MeshInstance3D) as MeshInstance3D
	var collision_shape := _ensure_child(COLLISION_NAME, CollisionShape3D) as CollisionShape3D

	if not lock_mesh:
		var grass_grid: Array = []
		var rock_surface_points: Array = []
		var edge_data: Array[Dictionary] = []
		_cached_edge_radii.resize(radial_segments + 1)

		# Precompute perimeter data shared between grass and rock
		for i in range(radial_segments + 1):
			var is_seam_end := (i == radial_segments)
			var angle_ratio := float(i) / float(radial_segments)
			var angle := 0.0 if is_seam_end else angle_ratio * TAU
			var dir := Vector3(cos(angle), 0.0, sin(angle))

			var shape_mult := shape_curve.sample(angle_ratio) * 2.0 if shape_curve else 1.0
			var base_r := island_radius * shape_mult
			var n_val := _noise.get_noise_2d(dir.x * island_radius, dir.z * island_radius)
			var r_mod := maxf(0.5, base_r + (n_val * noise_strength))

			var oh_noise := _noise.get_noise_2d((dir.x * island_radius) + 500.0, (dir.z * island_radius) + 500.0)
			var current_overhang := clampf(overhang_width + (oh_noise * overhang_width * 0.8), 0.05, r_mod * 0.85)
			var v_jitter := _noise.get_noise_2d((dir.x * island_radius) - 500.0, (dir.z * island_radius) - 500.0)
			var bot_radius := maxf(0.1, r_mod - current_overhang)

			_cached_edge_radii[i] = r_mod
			edge_data.append({
				"dir": dir,
				"r_mod": r_mod,
				"bot_radius": bot_radius,
				"v_jitter": v_jitter
			})

		var st := SurfaceTool.new()

		# Build grass surface and overhang rim
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		if grass_material:
			st.set_material(grass_material)
		else:
			var def_mat := StandardMaterial3D.new()
			def_mat.albedo_color = Color(0.2, 0.5, 0.2)
			st.set_material(def_mat)

		var rim_top_positions: Array[Vector3] = []
		var rim_bot_positions: Array[Vector3] = []
		var stride := radial_segments + 1

		for ring in range(grass_rings + 1):
			var ring_ratio := float(ring) / float(grass_rings)
			var current_ring_verts: Array[Vector3] = []

			for i in range(stride):
				var data := edge_data[i]
				var current_radius: float = data["r_mod"] * ring_ratio
				var pos: Vector3 = data["dir"] * current_radius
				pos.y = sample_top_height(pos.x, pos.z, ring_ratio)

				current_ring_verts.append(pos)

				var uv_x := remap(pos.x, -island_radius, island_radius, 0.0, 1.0)
				var uv_y := remap(pos.z, -island_radius, island_radius, 0.0, 1.0)

				st.set_color(Color.WHITE)
				st.set_uv(Vector2(uv_x, uv_y))
				st.add_vertex(pos)

				if ring == grass_rings:
					rim_top_positions.append(pos)
					var rim_y := pos.y - grass_thickness + (float(data["v_jitter"]) * overhang_jitter)
					var pos_bot: Vector3 = data["dir"] * float(data["bot_radius"])
					pos_bot.y = rim_y
					rim_bot_positions.append(pos_bot)

				if ring > 0 and i > 0:
					var current_idx := (ring * stride) + i
					var prev_idx := current_idx - 1
					var top_idx := ((ring - 1) * stride) + i
					var top_prev_idx := top_idx - 1

					st.add_index(top_prev_idx)
					st.add_index(prev_idx)
					st.add_index(current_idx)

					if ring > 1:
						st.add_index(top_prev_idx)
						st.add_index(current_idx)
						st.add_index(top_idx)

			grass_grid.append(current_ring_verts)

		# Overhang side walls
		var side_vert_base := (grass_rings + 1) * stride
		var uv_w := 1.0 / float(radial_segments)

		for i in range(radial_segments):
			var p1 := rim_top_positions[i]
			var p2 := rim_top_positions[i + 1]
			var p1_bot := rim_bot_positions[i]
			var p2_bot := rim_bot_positions[i + 1]

			st.set_color(Color.WHITE)
			st.set_uv(Vector2(i * uv_w, 0.0)); st.add_vertex(p1)
			st.set_uv(Vector2((i + 1) * uv_w, 0.0)); st.add_vertex(p2)
			st.set_uv(Vector2((i + 1) * uv_w, 1.0)); st.add_vertex(p2_bot)
			st.set_uv(Vector2(i * uv_w, 1.0)); st.add_vertex(p1_bot)

			var base := side_vert_base + (i * 4)
			st.add_index(base); st.add_index(base + 3); st.add_index(base + 1)
			st.add_index(base + 1); st.add_index(base + 3); st.add_index(base + 2)

		st.generate_normals()
		st.generate_tangents()
		var mesh := st.commit()

		# Build rock cone surface
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		if rock_material:
			st.set_material(rock_material)
		else:
			var def_rock := StandardMaterial3D.new()
			def_rock.albedo_color = Color(0.35, 0.3, 0.25)
			st.set_material(def_rock)

		var skew_n_x := _noise.get_noise_2d(4242.0, 4242.0)
		var skew_n_z := _noise.get_noise_2d(-4242.0, -4242.0)
		var tip_skew_vector := Vector3(skew_n_x, 0.0, skew_n_z) * skew_strength

		var vert_counter := 0
		var prev_ring_start := 0
		var rock_start_profile: Array[Vector3] = []
		var rock_end_profile: Array[Vector3] = []
		var bottom_ring_verts: Array[Vector3] = []

		for v in range(vertical_rings + 1):
			var v_ratio := float(v) / float(vertical_rings)
			var profile_scale := vertical_profile.sample(v_ratio) if vertical_profile else pow(1.0 - v_ratio, 0.8)
			profile_scale = maxf(0.0, profile_scale)

			var base_y := -grass_thickness - (island_height * v_ratio)
			var ring_start := vert_counter
			var current_ring_center := tip_skew_vector * (v_ratio * v_ratio)
			var prev_pos_in_ring := Vector3.ZERO

			for r in range(stride):
				var final_pos := Vector3.ZERO

				if v == 0:
					final_pos = rim_bot_positions[r]
				else:
					var data := edge_data[r]
					var current_radius: float = float(data["bot_radius"]) * profile_scale
					var pos: Vector3 = data["dir"] * current_radius
					pos.y = base_y
					pos += current_ring_center

					var n_amp := noise_strength * profile_scale
					var nx := _noise.get_noise_3d(pos.x, pos.y, pos.z) * n_amp
					var ny := _noise.get_noise_3d(pos.x + 100.0, pos.y, pos.z) * n_amp
					var nz := _noise.get_noise_3d(pos.x, pos.y, pos.z + 100.0) * n_amp

					final_pos = pos + Vector3(nx, ny, nz)
					final_pos.y = minf(final_pos.y, rim_bot_positions[r].y - 0.05)

					if v > 1 and v < vertical_rings and r < radial_segments and profile_scale > 0.05:
						var center_axis := Vector3(current_ring_center.x, final_pos.y, current_ring_center.z)
						var outward_normal := (final_pos - center_axis).normalized()
						if outward_normal.length_squared() > 0.5:
							rock_surface_points.append({
								"pos": final_pos,
								"normal": outward_normal
							})

				if v == vertical_rings:
					bottom_ring_verts.append(final_pos)

				if r == 0 and v > 0:
					rock_start_profile.append(final_pos)
				elif r == radial_segments and v > 0:
					rock_end_profile.append(final_pos)

				st.set_color(Color.WHITE)
				st.set_uv(Vector2((float(r) / float(radial_segments)) * 4.0, v_ratio))
				st.add_vertex(final_pos)
				vert_counter += 1

				if v > 0 and r > 0:
					var curr := ring_start + r
					var prev := prev_ring_start + r
					st.add_index(prev - 1); st.add_index(curr - 1); st.add_index(prev)

					if final_pos.distance_squared_to(prev_pos_in_ring) > 0.00001:
						st.add_index(prev); st.add_index(curr - 1); st.add_index(curr)

				prev_pos_in_ring = final_pos

			prev_ring_start = ring_start

		# Cap bottom if vertical_profile ends with radius > 0
		if bottom_ring_verts.size() > 2 and bottom_ring_verts[0].distance_squared_to(bottom_ring_verts[int(radial_segments / 2)]) > 0.001:
			var center_bot := Vector3.ZERO
			for bv in bottom_ring_verts:
				center_bot += bv
			center_bot /= float(bottom_ring_verts.size())
			var center_idx := vert_counter
			st.set_color(Color.WHITE)
			st.set_uv(Vector2(0.5, 1.0))
			st.add_vertex(center_bot)
			vert_counter += 1
			for r in range(radial_segments):
				st.set_color(Color.WHITE)
				st.set_uv(Vector2(float(r) / float(radial_segments), 1.0))
				st.add_vertex(bottom_ring_verts[r])
			for r in range(radial_segments):
				var curr_b := center_idx + 1 + r
				var next_b := center_idx + 1 + ((r + 1) % radial_segments)
				st.add_index(center_idx); st.add_index(curr_b); st.add_index(next_b)
			vert_counter += radial_segments

		# Stitch seam if shape_curve start and end differ
		if rim_top_positions[0].distance_to(rim_top_positions[radial_segments]) > 0.001:
			var prof0: Array[Vector3] = [rim_top_positions[0], rim_bot_positions[0]] + rock_start_profile
			var profN: Array[Vector3] = [rim_top_positions[radial_segments], rim_bot_positions[radial_segments]] + rock_end_profile
			var base_idx := vert_counter
			for k in range(prof0.size()):
				var uv_y := float(k) / float(maxi(prof0.size() - 1, 1))
				st.set_color(Color.WHITE); st.set_uv(Vector2(0.0, uv_y)); st.add_vertex(prof0[k])
				st.set_color(Color.WHITE); st.set_uv(Vector2(1.0, uv_y)); st.add_vertex(profN[k])
				if k > 0:
					var curr_0 := base_idx + k * 2
					var curr_N := base_idx + k * 2 + 1
					var prev_0 := base_idx + (k - 1) * 2
					var prev_N := base_idx + (k - 1) * 2 + 1
					st.add_index(prev_0); st.add_index(curr_N); st.add_index(curr_0)
					st.add_index(prev_0); st.add_index(prev_N); st.add_index(curr_N)

		st.generate_normals()
		st.generate_tangents()
		mesh = st.commit(mesh)

		mesh_instance.mesh = mesh
		if mesh.get_surface_count() > 0:
			collision_shape.shape = mesh.create_trimesh_shape()

		_cached_grass_grid = grass_grid.duplicate(true)
		_cached_rock_points = rock_surface_points.duplicate(true)

	generate_structures_and_decorations()

func generate_structures_and_decorations() -> void:
	generate_structures()
	generate_decorations()

func generate_structures() -> void:
	_placed_footprints.clear()
	_update_island_badge()

	var struct_root := _ensure_child(STRUCTURES_NAME, Node3D) as Node3D
	_clear_children_immediate(struct_root)

	if not enable_construction or not construction_group:
		return

	construction_group.sync_scenes_from_folder()

	var pool: Array[IslandPropEntry] = []
	var rim_margin := construction_group.rim_safety_margin
	var max_total := construction_group.max_total_structures

	for p in construction_group.props:
		if not p or not p.scene or not p.enabled:
			continue
		if excluded_scenes.has(p.scene.resource_path):
			continue
		pool.append(p)

	if max_structures_override > 0:
		max_total = max_structures_override

	if pool.is_empty():
		return

	var rng := RandomNumberGenerator.new()
	rng.seed = structure_seed

	var counts: Dictionary = {}
	var spawn_queue: Array[IslandPropEntry] = []

	for entry in pool:
		counts[entry] = 0
		for _i in range(entry.min_count):
			if spawn_queue.size() < max_total:
				spawn_queue.append(entry)
				counts[entry] += 1

	var safety := 0
	while spawn_queue.size() < max_total and safety < 200:
		safety += 1
		var candidates: Array[IslandPropEntry] = []
		var total_weight := 0.0
		for entry in pool:
			if counts[entry] < entry.max_count:
				candidates.append(entry)
				total_weight += entry.spawn_weight
		if candidates.is_empty() or total_weight <= 0.0:
			break

		var pick := rng.randf() * total_weight
		var accum := 0.0
		for entry in candidates:
			accum += entry.spawn_weight
			if pick <= accum:
				spawn_queue.append(entry)
				counts[entry] += 1
				break

	spawn_queue.sort_custom(func(a: IslandPropEntry, b: IslandPropEntry) -> bool:
		return (a.size.x * a.size.z) > (b.size.x * b.size.z)
	)

	var placed_idx := 0
	for entry in spawn_queue:
		var scale_factor := rng.randf_range(entry.min_scale, entry.max_scale)
		var half_extents := Vector2(
			(entry.size.x * scale_factor) * 0.5 + entry.clearance_padding,
			(entry.size.z * scale_factor) * 0.5 + entry.clearance_padding
		)

		for _attempt in range(40):
			var sample := _sample_zone_point(rng, entry.placement_zone, rim_margin)
			var pos_xz: Vector2 = sample["xz"]
			var yaw := _compute_prop_yaw(rng, entry.orientation_mode, pos_xz)

			if not _footprint_fits_island(pos_xz, half_extents, yaw, rim_margin, entry.max_slope_degrees):
				continue

			if _footprint_overlaps_existing(pos_xz, half_extents, yaw):
				continue

			var y_pos := sample_top_height(pos_xz.x, pos_xz.y) + entry.y_offset
			var normal := sample_top_normal(pos_xz.x, pos_xz.y)
			var inst := entry.scene.instantiate() as Node3D
			if not inst:
				continue

			var safe_label := entry.prop_label.strip_edges()
			if safe_label.is_empty():
				safe_label = "Prop"
			inst.name = "%s_%02d" % [safe_label.validate_node_name(), placed_idx]
			placed_idx += 1

			var basis := Basis.from_euler(Vector3(0.0, yaw, 0.0))
			if entry.align_to_slope:
				var up := normal
				var forward := basis.z
				var right := up.cross(forward).normalized()
				if right.length_squared() > 0.001:
					forward = right.cross(up).normalized()
					basis = Basis(right, up, forward)

			basis = basis.scaled(Vector3.ONE * scale_factor)
			inst.transform = Transform3D(basis, Vector3(pos_xz.x, y_pos, pos_xz.y))

			struct_root.add_child(inst)
			_assign_editor_owner(inst)

			if show_editor_labels and Engine.is_editor_hint():
				var lbl := Label3D.new()
				lbl.name = "PropLabel"
				lbl.text = "%s\n(%.1fm x %.1fm)" % [safe_label, entry.size.x * scale_factor, entry.size.z * scale_factor]
				lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
				lbl.font_size = 28
				lbl.outline_size = 8
				lbl.position = Vector3(0.0, entry.size.y + 0.6, 0.0)
				inst.add_child(lbl)

			_placed_footprints.append({
				"center": pos_xz,
				"half": half_extents,
				"grass_half": Vector2((entry.size.x * scale_factor) * 0.5, (entry.size.z * scale_factor) * 0.5),
				"yaw": yaw
			})
			break

func _sample_zone_point(rng: RandomNumberGenerator, zone: IslandPropEntry.PlacementZone, rim_margin: float) -> Dictionary:
	var angle := rng.randf() * TAU
	var max_r := maxf(0.5, sample_perimeter_radius_at_angle(angle) - rim_margin)
	var min_ratio := 0.0
	var max_ratio := 1.0

	match zone:
		IslandPropEntry.PlacementZone.CENTER_FOCAL:
			min_ratio = 0.0
			max_ratio = 0.35
		IslandPropEntry.PlacementZone.MID_RING:
			min_ratio = 0.3
			max_ratio = 0.75
		IslandPropEntry.PlacementZone.PERIMETER_EDGE:
			min_ratio = 0.68
			max_ratio = 0.98
		_:
			min_ratio = 0.0
			max_ratio = 0.95

	var ratio := lerpf(min_ratio, max_ratio, sqrt(rng.randf()))
	var r := max_r * ratio
	return {"xz": Vector2(cos(angle) * r, sin(angle) * r), "angle": angle}

func _compute_prop_yaw(rng: RandomNumberGenerator, mode: IslandPropEntry.OrientationMode, pos_xz: Vector2) -> float:
	match mode:
		IslandPropEntry.OrientationMode.FACE_FRONT_VIEW:
			return 0.0
		IslandPropEntry.OrientationMode.FACE_ISLAND_CENTER:
			if pos_xz.length_squared() < 0.01:
				return rng.randf() * TAU
			var to_center := (-pos_xz).normalized()
			return atan2(to_center.x, to_center.y)
		IslandPropEntry.OrientationMode.FACE_OUTWARD:
			if pos_xz.length_squared() < 0.01:
				return rng.randf() * TAU
			var outward := pos_xz.normalized()
			return atan2(outward.x, outward.y)
		_:
			return rng.randf() * TAU

func _footprint_fits_island(center: Vector2, half: Vector2, yaw: float, rim_margin: float, max_slope_deg: float) -> bool:
	var n := sample_top_normal(center.x, center.y)
	var slope_deg := rad_to_deg(acos(clampf(n.dot(Vector3.UP), -1.0, 1.0)))
	if slope_deg > max_slope_deg:
		return false

	var c := cos(yaw)
	var s := sin(yaw)
	var ax := Vector2(c, -s)
	var az := Vector2(s, c)

	var corners := [
		center + ax * half.x + az * half.y,
		center - ax * half.x + az * half.y,
		center + ax * half.x - az * half.y,
		center - ax * half.x - az * half.y
	]
	for pt in corners:
		var ang := atan2(pt.y, pt.x)
		var allowed_r := sample_perimeter_radius_at_angle(ang) - rim_margin
		if pt.length() > allowed_r:
			return false
	return true

func _footprint_overlaps_existing(center: Vector2, half: Vector2, yaw: float) -> bool:
	for fp in _placed_footprints:
		if _obb2d_overlap(center, half, yaw, fp["center"], fp["half"], fp["yaw"]):
			return true
	return false

func _obb2d_overlap(c1: Vector2, h1: Vector2, yaw1: float, c2: Vector2, h2: Vector2, yaw2: float) -> bool:
	var axes := [
		Vector2(cos(yaw1), -sin(yaw1)),
		Vector2(sin(yaw1), cos(yaw1)),
		Vector2(cos(yaw2), -sin(yaw2)),
		Vector2(sin(yaw2), cos(yaw2))
	]
	var a1_x: Vector2 = axes[0]; var a1_z: Vector2 = axes[1]
	var a2_x: Vector2 = axes[2]; var a2_z: Vector2 = axes[3]
	var delta := c2 - c1

	for axis in axes:
		var proj_dist := absf(delta.dot(axis))
		var r1 := absf(a1_x.dot(axis)) * h1.x + absf(a1_z.dot(axis)) * h1.y
		var r2 := absf(a2_x.dot(axis)) * h2.x + absf(a2_z.dot(axis)) * h2.y
		if proj_dist > (r1 + r2):
			return false
	return true

func _point_inside_any_structure(xz: Vector2) -> bool:
	for fp in _placed_footprints:
		var rel: Vector2 = xz - (fp["center"] as Vector2)
		var yaw: float = fp["yaw"]
		var gh: Vector2 = fp["grass_half"]
		var c := cos(-yaw)
		var s := sin(-yaw)
		var local_x := rel.x * c - rel.y * s
		var local_z := rel.x * s + rel.y * c
		if absf(local_x) <= gh.x and absf(local_z) <= gh.y:
			return true
	return false

func _update_island_badge() -> void:
	var existing := get_node_or_null(BADGE_NAME)
	if existing:
		remove_child(existing)
		existing.queue_free()

	if show_editor_labels and enable_construction and Engine.is_editor_hint():
		var badge := Label3D.new()
		badge.name = BADGE_NAME
		badge.text = "[%s] - %s" % [
			construction_label if not construction_label.is_empty() else "None",
			IslandConstructionGroup.TopTopology.keys()[top_topology].capitalize()
		]
		badge.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		badge.font_size = 42
		badge.outline_size = 12
		badge.modulate = Color(1.0, 0.92, 0.55)
		badge.position = Vector3(0.0, grass_bump_strength + 5.0, 0.0)
		add_child(badge)

func generate_decorations() -> void:
	var decor_node := _ensure_child(DECOR_NAME, Node3D) as Node3D
	_clear_children_immediate(decor_node)

	var mesh_instance := get_node_or_null(MESH_NAME) as MeshInstance3D
	var grass_grid := _cached_grass_grid
	var rock_surface_points := _cached_rock_points

	# Rock decorations MultiMesh
	var valid_meshes: Array[Mesh] = []
	for m in rock_decorations:
		if m != null:
			valid_meshes.append(m)

	if not valid_meshes.is_empty() and decoration_count > 0 and not rock_surface_points.is_empty():
		var rng := RandomNumberGenerator.new()
		rng.seed = noise_seed

		var instances_per_mesh := int(decoration_count / valid_meshes.size())
		var remainder := decoration_count % valid_meshes.size()

		for m_idx in range(valid_meshes.size()):
			var count := instances_per_mesh + (1 if m_idx < remainder else 0)
			if count <= 0:
				continue

			var mmi := MultiMeshInstance3D.new()
			mmi.name = "RockDecor_%d" % m_idx
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.instance_count = count
			mm.mesh = valid_meshes[m_idx]
			mmi.multimesh = mm

			decor_node.add_child(mmi)
			_assign_editor_owner(mmi)

			for i in range(count):
				var point_data: Dictionary = rock_surface_points[rng.randi() % rock_surface_points.size()]
				var pos: Vector3 = point_data["pos"]
				var y_axis: Vector3 = point_data["normal"]

				var x_axis := Vector3.UP.cross(y_axis).normalized()
				if x_axis.length_squared() < 0.001:
					x_axis = Vector3.RIGHT
				var z_axis := x_axis.cross(y_axis).normalized()

				var basis := Basis(x_axis, y_axis, z_axis).rotated(y_axis, rng.randf() * TAU)
				var s := rng.randf_range(min_scale, max_scale)
				mm.set_instance_transform(i, Transform3D(basis.scaled(Vector3.ONE * s), pos))

	# Grass MultiMesh and masking
	if grass_mesh and grass_per_quad > 0 and grass_grid.size() > 1:
		var rng := RandomNumberGenerator.new()
		rng.seed = noise_seed
		var final_grass_transforms: Array[Transform3D] = []
		var space_state := get_world_3d().direct_space_state if is_inside_tree() else null

		var mask_img: Image = grass_mask_texture.get_image() if grass_mask_texture else null
		var painted_colors := PackedColorArray()
		var grid_stride := radial_segments + 1
		var expected_top_verts := grass_grid.size() * grid_stride

		if use_vertex_color_mask and mesh_instance and mesh_instance.mesh is ArrayMesh:
			if mesh_instance.mesh.get_surface_count() > 0:
				var arrays := mesh_instance.mesh.surface_get_arrays(0)
				if arrays[Mesh.ARRAY_COLOR] != null:
					painted_colors = arrays[Mesh.ARRAY_COLOR]

		for r in range(grass_grid.size() - 1):
			var row_curr: Array = grass_grid[r]
			var row_next: Array = grass_grid[r + 1]
			var seg_limit := mini(radial_segments, mini(row_curr.size() - 1, row_next.size() - 1))

			for s in range(seg_limit):
				var v00: Vector3 = row_curr[s]
				var v10: Vector3 = row_curr[s + 1]
				var v01: Vector3 = row_next[s]
				var v11: Vector3 = row_next[s + 1]

				var quad_red := 1.0
				if use_vertex_color_mask and painted_colors.size() >= expected_top_verts:
					var c00 := painted_colors[r * grid_stride + s].r
					var c10 := painted_colors[r * grid_stride + s + 1].r
					var c01 := painted_colors[(r + 1) * grid_stride + s].r
					var c11 := painted_colors[(r + 1) * grid_stride + s + 1].r
					quad_red = (c00 + c10 + c01 + c11) * 0.25

				if quad_red < mask_threshold:
					continue

				for _g in range(grass_per_quad):
					var u := rng.randf()
					var v := rng.randf()
					var pos := v00.lerp(v10, u).lerp(v01.lerp(v11, u), v)

					if mask_grass_under_structures and not _placed_footprints.is_empty():
						if _point_inside_any_structure(Vector2(pos.x, pos.z)):
							continue

					if mask_img:
						var uv_x := clampf(remap(pos.x, -island_radius, island_radius, 0.0, 1.0), 0.0, 1.0)
						var uv_y := clampf(remap(pos.z, -island_radius, island_radius, 0.0, 1.0), 0.0, 1.0)
						var px := int(uv_x * float(mask_img.get_width() - 1))
						var py := int(uv_y * float(mask_img.get_height() - 1))
						if mask_img.get_pixel(px, py).r < mask_threshold:
							continue

					if detect_overhead_models and space_state:
						var global_pos := to_global(pos)
						var query := PhysicsRayQueryParameters3D.create(
							global_pos + Vector3(0.0, 3.0, 0.0),
							global_pos
						)
						query.collision_mask = obstacle_collision_mask
						query.exclude = [get_rid()]
						if not space_state.intersect_ray(query).is_empty():
							continue

					var t := Transform3D.IDENTITY
					t.origin = pos
					t = t.rotated_local(Vector3.UP, rng.randf() * TAU)
					t = t.scaled_local(Vector3.ONE * rng.randf_range(0.8, 1.2))
					final_grass_transforms.append(t)

		if not final_grass_transforms.is_empty():
			var grass_mmi := MultiMeshInstance3D.new()
			grass_mmi.name = "GrassMultiMesh"
			if grass_mesh_material:
				grass_mmi.material_override = grass_mesh_material

			var gmm := MultiMesh.new()
			gmm.transform_format = MultiMesh.TRANSFORM_3D
			gmm.instance_count = final_grass_transforms.size()
			gmm.mesh = grass_mesh
			grass_mmi.multimesh = gmm

			decor_node.add_child(grass_mmi)
			_assign_editor_owner(grass_mmi)

			for i in range(final_grass_transforms.size()):
				gmm.set_instance_transform(i, final_grass_transforms[i])
